package com.elovirta.pdf.common;

import net.sf.saxon.s9api.*;
import org.apache.tools.ant.Project;
import org.dita.dost.log.DITAOTAntLogger;
import org.dita.dost.util.XMLUtils;
import org.json.JSONException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.skyscreamer.jsonassert.JSONCompareMode;

import java.io.*;
import java.net.URISyntaxException;
import java.nio.charset.StandardCharsets;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.skyscreamer.jsonassert.JSONAssert.assertEquals;

public class ThemeReaderTest {

    private XMLUtils xmlUtils;
    private ThemeReader reader;

    @BeforeEach
    public void setUp() {
        final DITAOTAntLogger logger = new DITAOTAntLogger(new Project());
        xmlUtils = new XMLUtils();
        xmlUtils.setLogger(logger);
        reader = new ThemeReader(xmlUtils.getProcessor(), logger);
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "image.json",
            "image.yaml"
    })
    public void read_normalizeImage(final String template) throws URISyntaxException, SaxonApiException, JSONException {
        final XdmValue act = reader.read(new File(getClass().getClassLoader().getResource("src/" + template).toURI()));

        final String image = getClass().getClassLoader().getResource("src/" + template).toURI().resolve("image/logo.svg").toString();
        final String exp = "{"
//                + "\"style\":{"
//                + "\"body\":{\"background-image\":\"" + "image/logo.svg" + "\"},"
//                + "\"topic\":{\"background-image\":\"url('" + "image/logo.svg" + "')\"},"
//                + "\"topic-topic\":{\"background-image\":\"url('" + "image/logo.svg" + "')\"}"
//                + "},"
                + "\"style-body-background-image\":\"url('" + image + "')\","
                + "\"style-topic-background-image\":\"url('" + image + "')\","
                + "\"style-topic-topic-background-image\":\"url('" + image + "')\""
                +"}";
        assertEquals(exp, toString(act),
                JSONCompareMode.STRICT);
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "authored.json",
            "authored.yaml",
            "theme.json",
            "theme.yaml",
            "empty.json",
            "empty.yaml",
            "variable.json",
            "variable.yaml"
    })
    public void read_normalize(final String template) throws URISyntaxException, SaxonApiException, JSONException {
        final XdmValue act = reader.read(new File(getClass().getClassLoader().getResource("src/" + template).toURI()));

        assertEquals(readToString("exp/" + template.substring(0, template.indexOf(".")) + ".json"), toString(act),
                JSONCompareMode.STRICT);
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "flatten.json",
            "flatten.yaml"
    })
    public void read_flatten(final String template) throws URISyntaxException, SaxonApiException, JSONException {
        final XdmValue act = reader.read(new File(getClass().getClassLoader().getResource("src/" + template).toURI()));

        assertEquals(readToString("exp/" + template.substring(0, template.indexOf(".")) + ".json"), toString(act),
                JSONCompareMode.STRICT);
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "size.json",
            "size.yaml"
    })
    public void read_normalize_single(final String template) throws URISyntaxException, SaxonApiException, JSONException {
        final XdmValue act = reader.read(new File(getClass().getClassLoader().getResource("src/" + template).toURI()));

        assertEquals(readToString("exp/" + template.substring(0, template.indexOf(".")) + ".json"), toString(act),
                JSONCompareMode.STRICT);
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "default.json",
            "default.yaml"
    })
    public void read_default(final String template) throws URISyntaxException, SaxonApiException, JSONException {
        final XdmValue act = reader.read(new File(getClass().getClassLoader().getResource("src/" + template).toURI()));

        assertEquals(readToString("exp/" + template.substring(0, template.indexOf(".")) + ".json"), toString(act),
                JSONCompareMode.STRICT);
    }

    private String readToString(final String name) {
        final InputStream baseInput = getClass().getClassLoader().getResourceAsStream(name);
        return new BufferedReader(new InputStreamReader(baseInput, StandardCharsets.UTF_8))
                .lines()
                .collect(Collectors.joining("\n"));
    }

    private String toString(final XdmValue act) throws SaxonApiException {
        final StringWriter buf = new StringWriter();
        final Serializer serializer = xmlUtils.getProcessor().newSerializer(buf);
        serializer.setOutputProperty(Serializer.Property.METHOD, "json");
        serializer.serializeXdmValue(act.itemAt(0));
        return buf.toString();
    }

    /**
     * The test resources have a default theme, too, so other tests pass even if the plug-in has none.
     */
    @Test
    public void defaultTheme_isInPlugin() {
        final long count = getClass().getClassLoader().resources("com/elovirta/pdf/default.json").count();

        assertEquals(2, count);
    }
}
