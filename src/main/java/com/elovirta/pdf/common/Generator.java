package com.elovirta.pdf.common;

import net.sf.saxon.s9api.XdmItem;

import java.io.File;

/**
 * Generates the files that style the output of one publishing plug-in.
 */
public interface Generator {
    /**
     * @param theme  theme from {@link ThemeReader#read(File)}
     * @param dstDir existing directory for the generated files
     */
    void generate(XdmItem theme, File dstDir);
}
