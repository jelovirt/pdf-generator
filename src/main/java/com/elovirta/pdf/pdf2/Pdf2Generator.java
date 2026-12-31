package com.elovirta.pdf.pdf2;

import com.elovirta.pdf.common.ClasspathResolver;
import com.elovirta.pdf.common.Generator;
import com.google.common.annotations.VisibleForTesting;
import net.sf.saxon.s9api.*;
import org.apache.tools.ant.BuildException;
import org.dita.dost.log.DITAOTLogger;

import javax.xml.transform.TransformerException;
import javax.xml.transform.URIResolver;
import java.io.File;
import java.util.HashMap;
import java.util.Map;

import static java.util.Collections.emptyMap;
import static java.util.Collections.singletonMap;
import static org.dita.dost.util.Configuration.configuration;

/**
 * Generates a customization of the <code>org.dita.pdf2</code> plug-in.
 */
public class Pdf2Generator implements Generator {
    private static final QName LANG = QName.fromClarkName("{}lang");
    private static final QName ATTR = QName.fromClarkName("{}attr");
    private static final QName VERSION = QName.fromClarkName("{}version");
    private static final QName FORMATTER = QName.fromClarkName("{}formatter");

    private final Processor processor;
    private final DITAOTLogger logger;
    private final String formatter;
    private final URIResolver resolver = new ClasspathResolver();
    private final XsltCompiler compiler;

    /**
     * @param formatter XSL-FO formatter: <code>ah</code>, <code>fop</code>, or <code>xep</code>
     */
    public Pdf2Generator(final Processor processor, final DITAOTLogger logger, final String formatter) {
        this.processor = processor;
        this.logger = logger;
        this.formatter = formatter;
        compiler = processor.newXsltCompiler();
        compiler.setURIResolver(resolver);
    }

    @Override
    public void generate(final XdmItem theme, final File dstDir) {
        generate(theme, dstDir, "front-matter.xsl", "xsl/fo/front-matter.xsl", null);
        generate(theme, dstDir, "commons.xsl", "xsl/fo/commons.xsl", null);
//        generate(theme, dstDir, "glossary.xsl", "xsl/fo/glossary.xsl", null);
        generate(theme, dstDir, "tables.xsl", "xsl/fo/tables.xsl", null);
        generate(theme, dstDir, "toc.xsl", "xsl/fo/toc.xsl", null);
        generate(theme, dstDir, "links.xsl", "xsl/fo/links.xsl", null);
        generate(theme, dstDir, "lists.xsl", "xsl/fo/lists.xsl", null);
        generate(theme, dstDir, "hi-domain.xsl", "xsl/fo/hi-domain.xsl", null);
//        generate(theme, dstDir, "index.xsl", "xsl/fo/index.xsl", null);
        generate(theme, dstDir, "preface.xsl", "xsl/fo/preface.xsl", null);
        generate(theme, dstDir, "pr-domain.xsl", "xsl/fo/pr-domain.xsl", null);
        generate(theme, dstDir, "hazard-d.xsl", "xsl/fo/hazard-d.xsl", null);
//        generate(theme, dstDir, "sw-domain.xsl", "xsl/fo/sw-domain.xsl", null);
        generate(theme, dstDir, "static-content.xsl", "xsl/fo/static-content.xsl", null);
//        generate(theme, dstDir, "task-elements.xsl", "xsl/fo/task-elements.xsl", null);
        generate(theme, dstDir, "topic.xsl", "xsl/fo/topic.xsl", null);
        generate(theme, dstDir, "task-elements.xsl", "xsl/fo/task-elements.xsl", null);
        generate(theme, dstDir, "layout-masters.xsl", "cfg/fo/layout-masters.xsl", null);
        generate(theme, dstDir, "front-matter.xsl", "cfg/fo/attrs/front-matter-attr.xsl", ATTR);
        generate(theme, dstDir, "commons.xsl", "cfg/fo/attrs/commons-attr.xsl", ATTR);
        generate(theme, dstDir, "glossary.xsl", "cfg/fo/attrs/glossary-attr.xsl", ATTR);
        generate(theme, dstDir, "layout-masters.xsl", "cfg/fo/attrs/layout-masters-attr.xsl", ATTR);
        generate(theme, dstDir, "static-content.xsl", "cfg/fo/attrs/static-content-attr.xsl", ATTR);
        generate(theme, dstDir, "tables.xsl", "cfg/fo/attrs/tables-attr.xsl", ATTR);
        generate(theme, dstDir, "toc.xsl", "cfg/fo/attrs/toc-attr.xsl", ATTR);
        generate(theme, dstDir, "tables.xsl", "cfg/fo/attrs/tables-attr.xsl", ATTR);
        generate(theme, dstDir, "basic-settings.xsl", "cfg/fo/attrs/basic-settings.xsl", ATTR);
        generate(theme, dstDir, "links.xsl", "cfg/fo/attrs/links-attr.xsl", ATTR);
        generate(theme, dstDir, "lists.xsl", "cfg/fo/attrs/lists-attr.xsl", ATTR);
        generate(theme, dstDir, "hi-domain.xsl", "cfg/fo/attrs/hi-domain-attr.xsl", ATTR);
        generate(theme, dstDir, "index.xsl", "cfg/fo/attrs/index-attr.xsl", ATTR);
        generate(theme, dstDir, "pr-domain.xsl", "cfg/fo/attrs/pr-domain-attr.xsl", ATTR);
//        generate(theme, dstDir, "preface.xsl", "cfg/fo/attrs/preface-attr.xsl", ATTR);
        generate(theme, dstDir, "sw-domain.xsl", "cfg/fo/attrs/sw-domain-attr.xsl", ATTR);
        generate(theme, dstDir, "markup-domain.xsl", "cfg/fo/attrs/markup-domain-attr.xsl", ATTR);
        generate(theme, dstDir, "ui-domain.xsl", "cfg/fo/attrs/ui-domain-attr.xsl", ATTR);
        generate(theme, dstDir, "xml-domain.xsl", "cfg/fo/attrs/xml-domain-attr.xsl", ATTR);
        generate(theme, dstDir, "hazard-d.xsl", "cfg/fo/attrs/hazard-d-attr.xsl", ATTR);
        generate(theme, dstDir, "topic.xsl", "cfg/fo/attrs/topic-attr.xsl", ATTR);
        generate(theme, dstDir, "task-elements.xsl", "cfg/fo/attrs/task-elements-attr.xsl", ATTR);
        generate(theme, dstDir, "shell.xsl", "xsl/fo/topic2fo_shell.xsl", null);
        for (String lang : new String[]{"de", "en", "es", "fi", "fr", "he", "it", "ja", "nl", "ro", "ru", "sl", "sv", "zh-CN"}) {
            generate(theme, dstDir, "vars.xsl", String.format("cfg/common/vars/%s.xml", lang), null,
                    singletonMap(LANG, new XdmAtomicValue(lang)));
        }
    }

    private void generate(final XdmItem theme,
                          final File dstDir,
                          final String name,
                          final String dst,
                          final QName mode) throws BuildException {
        generate(theme, dstDir, name, dst, mode, emptyMap());
    }

    @VisibleForTesting
    void generate(final XdmItem theme,
                  final File dstDir,
                  final String name,
                  final String dst,
                  final QName mode,
                  final Map<QName, XdmAtomicValue> params) throws BuildException {
        final File dstFile = new File(dstDir.toURI().resolve(dst));
        logger.info("Generating {0}", dstFile.toURI());
        try {
            final String stylesheetUri = String.format("classpath:/com/elovirta/pdf/pdf2/%s", name);
            final XsltExecutable executable = compiler.compile(resolver.resolve(stylesheetUri, null));
            final Xslt30Transformer transformer = executable.load30();
            final Map<QName, XdmAtomicValue> parameters = getParameters();
            parameters.putAll(params);
            transformer.setStylesheetParameters(parameters);
            transformer.setGlobalContextItem(theme);
            if (mode != null) {
                transformer.setInitialMode(mode);
            }
            final Serializer destination = processor.newSerializer(dstFile);
            destination.setOutputProperty(Serializer.Property.METHOD, "xml");
            transformer.applyTemplates(theme, destination);
            destination.close();
        } catch (SaxonApiException | TransformerException e) {
            throw new BuildException(String.format("Failed to generate stylesheet %s", name), e);
        }
    }

    private Map<QName, XdmAtomicValue> getParameters() {
        final Map<QName, XdmAtomicValue> parameters = new HashMap<>();
        parameters.put(VERSION, new XdmAtomicValue(configuration.get("otrelease")));
        parameters.put(FORMATTER, new XdmAtomicValue(formatter));
        return parameters;
    }
}
