package com.elovirta.pdf.typst;

import com.elovirta.pdf.common.ClasspathResolver;
import com.elovirta.pdf.common.ThemeReader;
import net.sf.saxon.s9api.*;
import org.apache.tools.ant.BuildException;
import org.apache.tools.ant.Project;
import org.dita.dost.log.DITAOTAntLogger;
import org.dita.dost.util.XMLUtils;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.ValueSource;

import javax.xml.transform.TransformerException;
import javax.xml.transform.stream.StreamSource;
import java.io.File;
import java.io.IOException;
import java.io.StringReader;
import java.io.StringWriter;
import java.net.URISyntaxException;
import java.nio.file.Files;
import java.nio.file.Path;

import static org.junit.jupiter.api.Assertions.*;

public class TypstGeneratorTest {

    private Processor processor;
    private ThemeReader reader;
    private TypstGenerator generator;
    @TempDir
    Path tempDir;

    @BeforeEach
    public void setUp() {
        final DITAOTAntLogger logger = new DITAOTAntLogger(new Project());
        final XMLUtils xmlUtils = new XMLUtils();
        xmlUtils.setLogger(logger);
        processor = xmlUtils.getProcessor();
        reader = new ThemeReader(processor, logger);
        generator = new TypstGenerator(processor, logger);
    }

    @ParameterizedTest
    @ValueSource(strings = {"empty", "typst", "typst-indent", "typst-title-font", "typst-chapter-toc"})
    public void generate(final String name) throws URISyntaxException, IOException {
        generator.generate(reader.read(resource("src/" + name + ".yaml")), tempDir.toFile());

        assertEquals(Files.readString(resource("exp/" + name + ".typ").toPath()), template());
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "typst-ast",
            "typst-ast-operators",
            "typst-ast-field"
    })
    public void serializeSyntaxTree(final String name)
            throws URISyntaxException, IOException, SaxonApiException, TransformerException {
        assertEquals(Files.readString(resource("exp/" + name + ".typ").toPath()),
                transform("src/" + name + ".xml", "ast2typ.xsl", "typst", "text") + "\n");
    }

    @ParameterizedTest
    @CsvSource({
            "typst-ast-unknown,XTDE0555",
            "typst-ast-dictionary-arg,XTDE0555",
            "typst-ast-positional,XTDE0555",
            "typst-ast-dotted-variable,XTDE0555",
            "typst-ast-operand-count,operand-count",
            "typst-ast-three-operands,operand-count",
            "typst-ast-unknown-operator,unknown-operator"
    })
    public void serializeSyntaxTree_invalid(final String name, final String errorCode) {
        final SaxonApiException e = assertThrows(SaxonApiException.class,
                () -> transform("src/" + name + ".xml", "ast2typ.xsl", "typst", "text"));

        assertEquals(errorCode, e.getErrorCode().getLocalName());
    }

    @Test
    public void simplifySyntaxTree_operators()
            throws URISyntaxException, IOException, SaxonApiException, TransformerException {
        assertEquals(Files.readString(resource("exp/typst-ast-simplify.xml").toPath()),
                transform("src/typst-ast-simplify.xml", "simplify.xsl", "simplify", "xml") + "\n");
    }

    private String transform(final String tree, final String stylesheet, final String mode, final String method)
            throws URISyntaxException, SaxonApiException, TransformerException {
        final XdmNode document = processor.newDocumentBuilder().build(new StreamSource(resource(tree)));
        final Xslt30Transformer transformer = processor.newXsltCompiler()
                .compile(new ClasspathResolver().resolve("classpath:/com/elovirta/pdf/typst/" + stylesheet, null))
                .load30();
        transformer.setInitialMode(new QName(mode));
        final StringWriter result = new StringWriter();
        final Serializer serializer = processor.newSerializer(result);
        serializer.setOutputProperty(Serializer.Property.METHOD, method);
        serializer.setOutputProperty(Serializer.Property.OMIT_XML_DECLARATION, "yes");
        serializer.setOutputProperty(Serializer.Property.INDENT, "no");
        transformer.applyTemplates(document.children().iterator().next(), serializer);
        return result.toString();
    }

    @Test
    public void generate_copiesImages() throws URISyntaxException, IOException {
        generator.generate(reader.read(resource("src/typst.yaml")), tempDir.toFile());

        assertArrayEquals(Files.readAllBytes(resource("src/image/logo.svg").toPath()),
                Files.readAllBytes(tempDir.resolve("theme/1-logo.svg")));
    }

    @ParameterizedTest
    @CsvSource({
            "logo.svg, 'image(\"theme/1-logo.svg\", width: 40pt)'",
            "logo-mm.svg, 'image(\"theme/1-logo-mm.svg\")'"
    })
    public void generate_imageSize(final String image, final String exp)
            throws URISyntaxException, IOException, SaxonApiException {
        generate("style-cover-background-image", "url('" + resource("src/image/" + image).toURI() + "')");

        assertTrue(template().contains(exp), template());
    }

    @Test
    public void generate_missingImage() {
        final String image = tempDir.resolve("missing.svg").toUri().toString();

        final BuildException e = assertThrows(BuildException.class, () ->
                generate("style-cover-background-image", "url('" + image + "')"));

        assertTrue(e.getMessage().contains("missing.svg"));
    }

    @ParameterizedTest
    @CsvSource({
            "12pt, 12pt",
            "0, 0pt",
            "2 * 1em, 2em",
            "(3 + 1) * 5pt, 20pt",
            "10mm - 2pt, 10mm - 2pt",
            "-1.5em, -1.5em",
            "24px, 18pt",
            "1pc, 12pt",
            "10pt div 4, 2.5pt",
            "6pt + from-parent(start-indent), 6pt"
    })
    public void generate_length(final String value, final String exp) throws SaxonApiException, IOException {
        generate("style-cover-title-space-before", value);

        assertTrue(template().contains("    v(" + exp + ")\n"), template());
    }

    @ParameterizedTest
    @ValueSource(strings = {"wide", "2pt * 3pt", "2pt +", "3"})
    public void generate_invalidLength(final String value) throws SaxonApiException, IOException {
        generate("style-cover-title-space-before", value);

        assertTrue(template().contains("    v(30%)\n"), template());
    }

    @ParameterizedTest
    @CsvSource({
            "navy, 'rgb(\"#000080\")'",
            "Black, black",
            "'#ABC', 'rgb(\"#abc\")'",
            "'rgb(1, 2, 3)', 'rgb(1, 2, 3)'"
    })
    public void generate_color(final String value, final String exp) throws SaxonApiException, IOException {
        generate("style-body-color", value);

        assertTrue(template().contains("set text(fill: " + exp + ")\n"), template());
    }

    private void generate(final String key, final String value) throws SaxonApiException {
        final String json = String.format("{\"%s\": \"%s\"}", key, value);
        final XdmItem theme = processor.newJsonBuilder().parseJson(new StringReader(json)).itemAt(0);
        generator.generate(theme, tempDir.toFile());
    }

    private String template() throws IOException {
        return Files.readString(tempDir.resolve(TypstGenerator.TEMPLATE));
    }

    private File resource(final String name) throws URISyntaxException {
        return new File(getClass().getClassLoader().getResource(name).toURI());
    }
}
