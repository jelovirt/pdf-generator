<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:axsl="http://www.w3.org/1999/XSL/Transform/alias"
                xmlns:fo="http://www.w3.org/1999/XSL/Format"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:array="http://www.w3.org/2005/xpath-functions/array"
                exclude-result-prefixes="axsl map array">

  <xsl:import href="../common/properties.xsl"/>

  <xsl:namespace-alias stylesheet-prefix="axsl" result-prefix="xsl"/>

  <xsl:output indent="no"/>

  <xsl:param name="version" select=". ?ot-version"/>
  <xsl:param name="formatter" select=". ?formatter"/>

  <xsl:variable name="page_mirror_margins" select="boolean(. ?page-mirror-margins)" as="xs:boolean"/>

  <xsl:variable name="root" select="."/>

  <xsl:template name="generate-attribute-set">
    <xsl:param name="prefix" as="xs:string"/>
    <xsl:param name="properties" select="$allProperties"/>
    <xsl:for-each select="$properties">
      <xsl:variable name="property" select="." as="xs:string"/>
      <xsl:variable name="key" select="concat($prefix, '-', $property)" as="item()*"/>
      <xsl:if test="map:contains($root, $key)">
        <xsl:choose>
          <xsl:when test="$formatter eq 'ah' and $property eq 'background-size-width'">
            <axsl:attribute name="axf:background-size">
              <xsl:value-of select="$root($key)"/>
              <xsl:text> </xsl:text>
              <xsl:value-of select="$root($prefix || '-background-size-height')"/>
            </axsl:attribute>
          </xsl:when>
          <xsl:when test="$formatter eq 'fop' and $property eq 'background-size-width'">
            <axsl:attribute name="fox:background-image-width">
              <xsl:value-of select="$root($key)"/>
            </axsl:attribute>
          </xsl:when>
          <xsl:when test="$formatter eq 'fop' and $property eq 'background-size-height'">
            <axsl:attribute name="fox:background-image-height">
              <xsl:value-of select="$root($key)"/>
            </axsl:attribute>
          </xsl:when>
          <xsl:when test="$formatter eq 'xep' and $property eq 'background-size-width'">
            <axsl:attribute name="rx:background-content-width">
              <xsl:value-of select="$root($key)"/>
            </axsl:attribute>
          </xsl:when>
          <xsl:when test="$formatter eq 'xep' and $property eq 'background-size-height'">
            <axsl:attribute name="rx:background-content-height">
              <xsl:value-of select="$root($key)"/>
            </axsl:attribute>
          </xsl:when>
          <xsl:otherwise>
            <axsl:attribute name="{$property}">
              <xsl:value-of select="$root($key)"/>
            </axsl:attribute>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:if>
    </xsl:for-each>
  </xsl:template>

  <xsl:template name="attribute-set">
    <xsl:param name="style" as="map(*)?"/>
    <xsl:param name="properties" select="$allProperties"/>
    <xsl:if test="exists($style)">
      <xsl:for-each select="$properties[exists($style(.))]">
        <axsl:attribute name="{.}">
          <xsl:value-of select="$style(.)"/>
        </axsl:attribute>
      </xsl:for-each>
    </xsl:if>
  </xsl:template>

  <xsl:template name="generate-namespace-node">
    <xsl:variable name="dummy" as="element()">
      <xsl:variable name="ns">
        <xsl:choose>
          <xsl:when test="exists($root ?plugin-name[normalize-space()])">
            <xsl:value-of select="$root ?plugin-name"/>
          </xsl:when>
          <xsl:when test="exists($root ?id[normalize-space()])">
            <xsl:value-of select="$root ?id"/>
          </xsl:when>
          <xsl:otherwise>com.elovirta.pdf.generated</xsl:otherwise>
        </xsl:choose>
      </xsl:variable>
      <dummy>
        <xsl:attribute name="xs:dummy" namespace="http://www.w3.org/2001/XMLSchema"/>
        <xsl:attribute name="e:dummy" namespace="{$ns}"/>
        <xsl:attribute name="dita-ot:dummy" namespace="http://dita-ot.sourceforge.net/ns/201007/dita-ot"/>
        <xsl:attribute name="ditaarch:dummy" namespace="http://dita.oasis-open.org/architecture/2005/"/>
        <xsl:attribute name="opentopic:dummy" namespace="http://www.idiominc.com/opentopic"/>
        <xsl:attribute name="opentopic-func:dummy" namespace="http://www.idiominc.com/opentopic/exsl/function"/>
        <xsl:attribute name="fox:dummy" namespace="http://xmlgraphics.apache.org/fop/extensions"/>
        <xsl:attribute name="rx:dummy" namespace="http://www.renderx.com/XSL/Extensions"/>
        <xsl:attribute name="axf:dummy" namespace="http://www.antennahouse.com/names/XSL/Extensions"/>
      </dummy>
    </xsl:variable>
    <xsl:variable name="namespaces" select="
      $dummy/namespace::xs,
      $dummy/namespace::e,
      $dummy/namespace::dita-ot,
      $dummy/namespace::ditaarch,
      $dummy/namespace::opentopic,
      $dummy/namespace::opentopic-func,
      $dummy/namespace::fox[$formatter eq 'fop'],
      $dummy/namespace::rx[$formatter eq 'xep'],
      $dummy/namespace::axf[$formatter eq 'ah']
    "/>
    <xsl:copy-of select="$namespaces"/>
    <xsl:attribute name="exclude-result-prefixes">xs e dita-ot ditaarch opentopic opentopic-func</xsl:attribute>
  </xsl:template>

  <xsl:template name="insert-content">
    <xsl:param name="id" as="xs:string"/>

    <axsl:call-template name="getVariable">
      <axsl:with-param name="id" select="'{$id}'" as="xs:string"/>
      <axsl:with-param name="params">
        <!-- TODO: only generate those params that are needed -->
        <title>
          <axsl:apply-templates select="$root" mode="dita-ot:title-metadata"/>
        </title>
        <topic>
          <fo:retrieve-marker retrieve-class-name="current-header"/>
        </topic>
        <topic-number>
          <fo:retrieve-marker retrieve-class-name="current-topic-number"/>
        </topic-number>
        <topic-title>
          <fo:retrieve-marker retrieve-class-name="current-topic-title"/>
        </topic-title>
        <!-- XXX: This may not be useful and should be removed -->
        <!--
        <chapter-or-part-or-appendix>
          <fo:retrieve-marker retrieve-class-name="current-header"/>
        </chapter-or-part-or-appendix>
        -->
        <chapter>
          <fo:retrieve-marker retrieve-class-name="current-chapter"/>
        </chapter>
        <chapter-title>
          <fo:retrieve-marker retrieve-class-name="current-chapter-title"/>
        </chapter-title>
        <chapter-number>
          <fo:retrieve-marker retrieve-class-name="current-chapter-number"/>
        </chapter-number>
        <part>
          <fo:retrieve-marker retrieve-class-name="current-part"/>
        </part>
        <part-number>
          <fo:retrieve-marker retrieve-class-name="current-part-number"/>
        </part-number>
        <part-title>
          <fo:retrieve-marker retrieve-class-name="current-part-title"/>
        </part-title>
        <appendix>
          <fo:retrieve-marker retrieve-class-name="current-appendix"/>
        </appendix>
        <appendix-number>
          <fo:retrieve-marker retrieve-class-name="current-appendix-number"/>
        </appendix-number>
        <appendix-title>
          <fo:retrieve-marker retrieve-class-name="current-appendix-title"/>
        </appendix-title>
        <page-number>
          <fo:page-number/>
        </page-number>
        <page-count>
          <fo:page-number-citation-last ref-id="{{$e:root-id}}"/>
        </page-count>
        <year>
          <axsl:value-of select="format-date(current-date(), '[Y0001]')"/>
        </year>
        <folio>
          <fo:page-number/>
        </folio>
        <folio-with-total>
          <!-- FIXME -->
          <fo:page-number/>
          <xsl:text> (</xsl:text>
          <fo:page-number-citation-last ref-id="{{$e:root-id}}"/>
          <xsl:text>)</xsl:text>
        </folio-with-total>
        <!--
        <heading>
          <fo:inline>
            <xsl:attribute name="xsl:use-attribute-sets">__body__odd__footer__heading</xsl:attribute>
            <fo:retrieve-marker retrieve-class-name="current-header"/>
          </fo:inline>
        </heading>
        <pagenum>
          <fo:inline>
            <xsl:attribute name="xsl:use-attribute-sets">__body__odd__footer__pagenum</xsl:attribute>
            <fo:page-number/>
          </fo:inline>
        </pagenum>
        -->
      </axsl:with-param>
    </axsl:call-template>
  </xsl:template>

</xsl:stylesheet>