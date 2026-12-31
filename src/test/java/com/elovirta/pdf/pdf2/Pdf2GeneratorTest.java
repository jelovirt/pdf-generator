package com.elovirta.pdf.pdf2;

import net.sf.saxon.s9api.*;
import org.apache.tools.ant.Project;
import org.dita.dost.log.DITAOTAntLogger;
import org.dita.dost.util.XMLUtils;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import java.nio.file.Files;
import java.nio.file.Path;

import static java.util.Collections.emptyMap;
import static org.junit.jupiter.api.Assertions.assertTrue;

public class Pdf2GeneratorTest {

    private Pdf2Generator generator;
    private XPathCompiler xpathCompiler;

    @BeforeEach
    public void setUp() {
        final DITAOTAntLogger logger = new DITAOTAntLogger(new Project());
        final XMLUtils xmlUtils = new XMLUtils();
        xmlUtils.setLogger(logger);
        xpathCompiler = xmlUtils.getProcessor().newXPathCompiler();
        generator = new Pdf2Generator(xmlUtils.getProcessor(), logger, "fop");
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "front-matter.xsl",
            "commons.xsl",
            "tables.xsl",
            "toc.xsl",
            "links.xsl",
            "lists.xsl",
            "pr-domain.xsl",
            "static-content.xsl",
            "topic.xsl",
            "layout-masters.xsl",
            "front-matter.xsl",
            "commons.xsl",
            "layout-masters.xsl",
            "static-content.xsl",
            "tables.xsl",
            "task-elements.xsl",
            "toc.xsl",
            "tables.xsl",
            //"basic-settings.xsl",
            "links.xsl",
            "lists.xsl",
            "pr-domain.xsl",
            "topic.xsl",
//            "shell.xsl",
//            "vars.xsl"
    })
    public void generate_empty(final String stylesheet, final @TempDir Path tempDir) throws SaxonApiException {
        final XdmItem theme = xpathCompiler.evaluateSingle("parse-json(.)", new XdmAtomicValue("{\"style\":{}}"));

        generator.generate(theme, tempDir.toFile(), stylesheet, stylesheet, null, emptyMap());
        generator.generate(theme, tempDir.toFile(), stylesheet, stylesheet, QName.fromClarkName("{}attr"), emptyMap());

        assertTrue(Files.exists(tempDir.resolve(stylesheet)));
    }

    @Test
    public void generate_empty_shell(final @TempDir Path tempDir) throws SaxonApiException {
        final String stylesheet = "shell.xsl";
        final XdmItem theme = xpathCompiler.evaluateSingle("parse-json(.)", new XdmAtomicValue("{\"style\":{}}"));

        generator.generate(theme, tempDir.toFile(), stylesheet, stylesheet, null, emptyMap());

        assertTrue(Files.exists(tempDir.resolve(stylesheet)));
    }

    @Test
    public void generate_empty_basicSettings(final @TempDir Path tempDir) throws SaxonApiException {
        final String stylesheet = "basic-settings.xsl";
        final XdmItem theme = xpathCompiler.evaluateSingle("parse-json(.)", new XdmAtomicValue("{\"style\":{}}"));

        generator.generate(theme, tempDir.toFile(), stylesheet, stylesheet, QName.fromClarkName("{}attr"), emptyMap());

        assertTrue(Files.exists(tempDir.resolve(stylesheet)));
    }
}
