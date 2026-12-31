package com.elovirta.pdf.common;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.dataformat.yaml.YAMLFactory;
import net.sf.saxon.s9api.*;
import org.apache.tools.ant.BuildException;
import org.dita.dost.log.DITAOTLogger;

import javax.xml.transform.TransformerException;
import javax.xml.transform.URIResolver;
import java.io.File;
import java.io.FileReader;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.net.URI;
import java.util.Map;

import static java.util.Collections.singletonMap;

/**
 * Reads JSON and YAML theme files.
 */
public class ThemeReader {
    /**
     * Magic extends for build-in theme.
     */
    private static final String DEFAULT_EXTENDS = "default";
    private static final URI DEFAULT_EXTENDS_URI = URI.create("classpath:/com/elovirta/pdf/default.json");
    private static final String MERGE_STYLESHEET = "classpath:/com/elovirta/pdf/common/merge.xsl";

    private final Processor processor;
    private final DITAOTLogger logger;
    private final URIResolver resolver = new ClasspathResolver();
    private final XsltExecutable executable;
    private final Xslt30Transformer transformer;
    private final XPathCompiler xpathCompiler;
    private final ObjectMapper yamlReader = new ObjectMapper(new YAMLFactory());
    private final ObjectMapper jsonWriter = new ObjectMapper();

    public ThemeReader(final Processor processor, final DITAOTLogger logger) {
        this.processor = processor;
        this.logger = logger;
        final XsltCompiler compiler = processor.newXsltCompiler();
        compiler.setURIResolver(resolver);
        try {
            executable = compiler.compile(resolver.resolve(MERGE_STYLESHEET, null));
            transformer = executable.load30();
        } catch (SaxonApiException | TransformerException e) {
            throw new BuildException(String.format("Failed to parse stylesheet %s", MERGE_STYLESHEET), e);
        }
        xpathCompiler = processor.newXPathCompiler();
        xpathCompiler.declareNamespace("map", "http://www.w3.org/2005/xpath-functions/map");
    }

    /**
     * Read a theme file and the themes that it extends.
     *
     * @return flat map, where keys are paths such as <code>style-body-color</code>, and variables and shorthand
     * properties are resolved
     */
    public XdmItem read(final File template) {
        logger.info("Reading {0}", template.toURI());
        final String name = template.getName().toLowerCase();
        final XdmItem merged;
        // XXX: Saxon's JSON functions don't use URIResolver, so have to parse manually
        if (name.endsWith(".yml") || name.endsWith(".yaml")) {
            merged = parseYamlTemplate(parseYaml(template.toURI()), template.toURI());
        } else {
            merged = parseJsonTemplate(template);
        }
        return resolveVariables(merged);
    }

    private XdmItem resolveVariables(final XdmItem base) {
        try {
            final XdmValue resolved = transformer.callFunction(QName.fromClarkName("{x}resolve"), new XdmValue[]{
                    base
            });
            final XdmValue expanded = transformer.callFunction(QName.fromClarkName("{x}expandShorthand"), new XdmValue[]{
                    resolved
            });
            return expanded.itemAt(0);
        } catch (SaxonApiException e) {
            throw new BuildException("Failed to resolve variables", e);
        }
    }

    private XdmItem parseJsonTemplate(final File template) {
        try (var in = new FileReader(template)){
            final XdmValue theme = processor.newJsonBuilder().parseJson(in);
            final Xslt30Transformer transformer = executable.load30();
            final Map<QName, XdmItem> parameters = singletonMap(
                    QName.fromClarkName("{}base-url"), new XdmAtomicValue(template.toURI())
            );
            transformer.setStylesheetParameters(parameters);
            transformer.setGlobalContextItem(theme.itemAt(0));
            return transformer.applyTemplates(theme).itemAt(0);
        } catch (SaxonApiException e) {
            throw new BuildException(String.format("Failed to parse template %s", template), e);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    private XdmItem parseYamlTemplate(final XdmItem base, final URI url) {
        try {
            final XdmItem extendsValue = xpathCompiler.evaluateSingle(". ?extends", base);
            if (extendsValue != null && extendsValue.getStringValue().equals(DEFAULT_EXTENDS)) {
                final XPathSelector selector = xpathCompiler.compile("json-doc(.)").load();
                selector.setURIResolver(resolver);
                selector.setContextItem(new XdmAtomicValue(DEFAULT_EXTENDS_URI));
                final XdmItem extendsRes = selector.evaluateSingle();
                final XdmValue merged = transformer.callFunction(QName.fromClarkName("{x}merge"), new XdmValue[]{
                        normalize(extendsRes, DEFAULT_EXTENDS_URI),
                        normalize(base, url)
                });
                final XdmValue added = xpathCompiler.evaluateSingle("map:remove(map:put(., 'extends-default', true()), 'extends')", merged.itemAt(0));
                return added.itemAt(0);
            } else if (extendsValue != null) {
                final URI extendsUri = url.resolve(extendsValue.getStringValue());
                final XdmItem extendsRes = parseYamlTemplate(parseYaml(extendsUri), url);
                final XdmValue merged = transformer.callFunction(QName.fromClarkName("{x}merge"), new XdmValue[]{
                        extendsRes, normalize(base, url)
                });
                final XdmValue added = xpathCompiler.evaluateSingle("map:remove(., 'extends')", merged.itemAt(0));
                return added.itemAt(0);
            } else {
                return normalize(base, url).itemAt(0);
            }
        } catch (SaxonApiException e) {
            throw new BuildException(String.format("Failed to parse template %s", url), e);
        }
    }

    private XdmItem normalize(XdmItem in, URI base) {
        try {
            return transformer.callFunction(QName.fromClarkName("{x}normalize"), new XdmValue[]{
                    transformer.callFunction(QName.fromClarkName("{x}flatten"), new XdmValue[]{
                            in
                    }), XdmEmptySequence.getInstance(), new XdmAtomicValue(base)
            }).itemAt(0);
        } catch (SaxonApiException e) {
            throw new RuntimeException(e);
        }
    }

    private XdmItem parseYaml(final URI abs) {
        try {
            final Object yaml = yamlReader.readValue(abs.toURL(), Object.class);
            final String json = jsonWriter.writeValueAsString(yaml);
            final XdmValue xdmItems = processor.newJsonBuilder().parseJson(json);
            return xdmItems.itemAt(0);
        } catch (SaxonApiException | IOException e) {
            throw new BuildException("Failed to convert YAML to JSON: " + e.getMessage(), e);
        }
    }
}
