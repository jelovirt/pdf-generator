package com.elovirta.pdf.typst;

import com.elovirta.pdf.common.ClasspathResolver;
import com.elovirta.pdf.common.Generator;
import net.sf.saxon.s9api.*;
import org.apache.tools.ant.BuildException;
import org.dita.dost.log.DITAOTLogger;

import javax.xml.stream.XMLInputFactory;
import javax.xml.stream.XMLStreamException;
import javax.xml.stream.XMLStreamReader;
import javax.xml.transform.TransformerException;
import javax.xml.transform.URIResolver;
import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Generates a template for the <code>com.elovirta.typst</code> plug-in, and copies the images that it uses.
 */
public class TypstGenerator implements Generator {
    /** File name of the generated template. */
    public static final String TEMPLATE = "template.typ";
    /**
     * Directory for images. Typst can read only files in the project directory, where a separate directory keeps
     * the images of the theme apart from the images of the publication.
     */
    static final String IMAGE_DIR = "theme";
    private static final String STYLESHEET = "classpath:/com/elovirta/pdf/typst/template.xsl";
    private static final Pattern IMAGE_URL = Pattern.compile("^url\\('(.+)'\\)$");
    private static final Pattern PIXELS = Pattern.compile("^\\s*(\\d+(?:\\.\\d+)?)(?:px)?\\s*$");

    private final Processor processor;
    private final DITAOTLogger logger;
    private final XsltExecutable executable;

    public TypstGenerator(final Processor processor, final DITAOTLogger logger) {
        this.processor = processor;
        this.logger = logger;
        final URIResolver resolver = new ClasspathResolver();
        final XsltCompiler compiler = processor.newXsltCompiler();
        compiler.setURIResolver(resolver);
        try {
            executable = compiler.compile(resolver.resolve(STYLESHEET, null));
        } catch (SaxonApiException | TransformerException e) {
            throw new BuildException(String.format("Failed to parse stylesheet %s", STYLESHEET), e);
        }
    }

    @Override
    public void generate(final XdmItem theme, final File dstDir) {
        final File template = new File(dstDir, TEMPLATE);
        logger.info("Generating {0}", template.toURI());
        final XdmMap localized = copyImages((XdmMap) theme, dstDir.toPath());
        try {
            final Xslt30Transformer transformer = executable.load30();
            transformer.setMessageHandler(message -> logger.warn(message.getContent().getStringValue()));
            transformer.setGlobalContextItem(localized);
            transformer.applyTemplates(localized, transformer.newSerializer(template));
        } catch (SaxonApiException e) {
            throw new BuildException("Failed to generate Typst template", e);
        }
    }

    /**
     * Copy the images of the theme, and change the references to paths that are relative to the template. SVG images
     * without a size in the theme get the size that they have in PDF2 output.
     */
    private XdmMap copyImages(final XdmMap theme, final Path dstDir) {
        final Map<URI, String> paths = new HashMap<>();
        XdmMap result = theme;
        for (final XdmAtomicValue key : theme.keySet()) {
            if (key.getStringValue().endsWith("background-image")) {
                final Matcher url = IMAGE_URL.matcher(theme.get(key).itemAt(0).getStringValue());
                if (url.matches()) {
                    final String path = paths.computeIfAbsent(URI.create(url.group(1)),
                            image -> copyImage(image, dstDir, paths.size()));
                    result = result.put(key, new XdmAtomicValue(path));
                    final String size = key.getStringValue().replaceFirst("image$", "size-");
                    final XdmAtomicValue width = new XdmAtomicValue(size + "width");
                    if (!theme.containsKey(width) && !theme.containsKey(new XdmAtomicValue(size + "height"))) {
                        final Optional<String> svgWidth = getSvgWidth(dstDir.resolve(path));
                        if (svgWidth.isPresent()) {
                            result = result.put(width, new XdmAtomicValue(svgWidth.get()));
                        }
                    }
                }
            }
        }
        return result;
    }

    /**
     * @param index number that makes the file name unique
     * @return path of the copy, relative to the destination directory
     */
    private String copyImage(final URI image, final Path dstDir, final int index) {
        final String name = Path.of(image.getPath()).getFileName().toString();
        final String path = String.format("%s/%d-%s", IMAGE_DIR, index + 1, name);
        try (InputStream in = image.toURL().openStream()) {
            Files.createDirectories(dstDir.resolve(IMAGE_DIR));
            Files.copy(in, dstDir.resolve(path), StandardCopyOption.REPLACE_EXISTING);
        } catch (IOException e) {
            throw new BuildException(String.format("Failed to copy image %s of the theme", image), e);
        }
        return path;
    }

    /**
     * Get the width that an SVG image has in PDF2 output, where a pixel is 1/72 inch. In Typst, it is 1/96 inch.
     *
     * @return width in points, or empty if the image is not SVG or its width is not in pixels
     */
    private static Optional<String> getSvgWidth(final Path image) {
        if (!image.toString().toLowerCase().endsWith(".svg")) {
            return Optional.empty();
        }
        final XMLInputFactory factory = XMLInputFactory.newInstance();
        factory.setProperty(XMLInputFactory.SUPPORT_DTD, false);
        try (InputStream in = Files.newInputStream(image)) {
            final XMLStreamReader reader = factory.createXMLStreamReader(in);
            while (!reader.isStartElement()) {
                reader.next();
            }
            return Optional.ofNullable(reader.getAttributeValue(null, "width"))
                    .map(PIXELS::matcher)
                    .filter(Matcher::matches)
                    .map(width -> width.group(1) + "pt");
        } catch (IOException | XMLStreamException e) {
            throw new BuildException(String.format("Failed to read image %s of the theme", image), e);
        }
    }
}
