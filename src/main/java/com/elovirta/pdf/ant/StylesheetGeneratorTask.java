package com.elovirta.pdf.ant;

import com.elovirta.pdf.common.Generator;
import com.elovirta.pdf.common.ThemeReader;
import com.elovirta.pdf.pdf2.Pdf2Generator;
import net.sf.saxon.s9api.Processor;
import net.sf.saxon.s9api.XdmItem;
import org.apache.tools.ant.BuildException;
import org.apache.tools.ant.Project;
import org.apache.tools.ant.Task;
import org.dita.dost.log.DITAOTAntLogger;
import org.dita.dost.util.XMLUtils;

import java.io.File;
import java.io.IOException;
import java.nio.file.Files;

import static org.dita.dost.util.Constants.ANT_REFERENCE_XML_UTILS;

public class StylesheetGeneratorTask extends Task {
    private static final String DEFAULT_FORMATTER = "fop";

    private File template;
    private File dstDir;
    private Processor processor;
    private DITAOTAntLogger logger;

    @Override
    public void init() {
        logger = new DITAOTAntLogger(getProject());
        logger.setTask(this);
        XMLUtils xmlUtils = getProject().getReference(ANT_REFERENCE_XML_UTILS);
        if (xmlUtils == null) {
            xmlUtils = new XMLUtils();
            xmlUtils.setLogger(new DITAOTAntLogger(getProject()));
        }
        processor = xmlUtils.getProcessor();
    }

    @Override
    public void execute() throws BuildException {
        try {
            Files.createDirectories(dstDir.toPath());
        } catch (IOException e) {
            throw new BuildException("Failed to generate stylesheet directory", e);
        }

        final XdmItem theme = new ThemeReader(processor, logger).read(template);
        getProject().log("Template:" + theme, Project.MSG_DEBUG);
        createGenerator().generate(theme, dstDir);
    }

    private Generator createGenerator() {
        final String formatter = getProject().getProperty("pdf.formatter");
        return new Pdf2Generator(processor, logger, formatter != null ? formatter : DEFAULT_FORMATTER);
    }

    public void setTemplate(final String template) {
        this.template = new File(template).getAbsoluteFile();
    }

    public void setTodir(final File dstDir) {
        this.dstDir = dstDir;
    }
}
