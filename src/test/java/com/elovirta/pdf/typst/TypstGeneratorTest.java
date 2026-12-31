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

    @Test
    public void serializeSyntaxTree() throws URISyntaxException, IOException, SaxonApiException, TransformerException {
        assertEquals(Files.readString(resource("exp/typst-ast.typ").toPath()), serialize("src/typst-ast.xml") + "\n");
    }

    @Test
    public void serializeSyntaxTree_unknownSyntax() {
        final SaxonApiException e = assertThrows(SaxonApiException.class, () -> serialize("src/typst-ast-unknown.xml"));

        assertEquals("XTDE0555", e.getErrorCode().getLocalName());
    }

    @Test
    public void serializeSyntaxTree_argumentInDictionary() {
        final SaxonApiException e = assertThrows(SaxonApiException.class,
                () -> serialize("src/typst-ast-dictionary-arg.xml"));

        assertEquals("XTDE0555", e.getErrorCode().getLocalName());
    }

    private String serialize(final String tree)
            throws URISyntaxException, SaxonApiException, TransformerException {
        final XdmNode document = processor.newDocumentBuilder().build(new StreamSource(resource(tree)));
        final Xslt30Transformer transformer = processor.newXsltCompiler()
                .compile(new ClasspathResolver().resolve("classpath:/com/elovirta/pdf/typst/ast2typ.xsl", null))
                .load30();
        transformer.setInitialMode(new QName("typst"));
        final StringWriter result = new StringWriter();
        final Serializer serializer = processor.newSerializer(result);
        serializer.setOutputProperty(Serializer.Property.METHOD, "text");
        transformer.applyTemplates(document.children().iterator().next(), serializer);
        return result.toString();
    }

    @Test
    public void generate_copiesImages() throws URISyntaxException, IOException {
        generator.generate(reader.read(resource("src/typst.yaml")), tempDir.toFile());

        assertArrayEquals(Files.readAllBytes(resource("src/image/logo.svg").toPath()),
                Files.readAllBytes(tempDir.resolve("theme/1-logo.svg")));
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
