<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:op="http://com.elovirta.pdf/typst/operator"
                xmlns:std="http://com.elovirta.pdf/typst/std"
                xmlns:tpl="http://com.elovirta.pdf/typst/template">

  <!-- Typst functions that are the same in all templates. A template has only those that it uses. -->

  <xsl:variable name="indented-function" as="element(t:group)">
    <t:group>
      <t:comment>Indent a block. The outer block has only the spacing that rules set, not the background and the borders.</t:comment>
      <t:let name="indented">
        <t:params>
          <t:param name="padding" spread="true"/>
          <t:param name="body"/>
        </t:params>
        <std:block break="true">
          <t:arg name="width"><t:length>100%</t:length></t:arg>
          <t:arg name="fill"><t:literal>none</t:literal></t:arg>
          <t:arg name="stroke"><t:literal>none</t:literal></t:arg>
          <t:arg name="inset">
            <t:method name="named">
              <t:variable name="padding"/>
            </t:method>
          </t:arg>
          <t:variable name="body"/>
        </std:block>
      </t:let>
    </t:group>
  </xsl:variable>

  <xsl:variable name="margin-block-function" as="element(t:group)">
    <t:group>
      <t:comment>Content of a header or a footer. The padding is relative to the text area, so negative values extend it.</t:comment>
      <t:let name="margin-block">
        <t:params>
          <t:param name="position"/>
          <t:param name="padding" spread="true"/>
          <t:param name="body"/>
        </t:params>
        <std:block break="true">
          <t:arg name="width"><t:length>100%</t:length></t:arg>
          <t:arg name="height"><t:length>100%</t:length></t:arg>
          <std:align>
            <t:variable name="position"/>
            <std:pad>
              <t:spread><t:variable name="padding"/></t:spread>
              <t:variable name="body"/>
            </std:pad>
          </std:align>
        </std:block>
      </t:let>
    </t:group>
  </xsl:variable>

  <!-- Requires the heading-styles variable. -->
  <xsl:variable name="title-functions" as="element(t:group)+">
    <t:group>
      <t:let name="heading-style">
        <t:params>
          <t:param name="it"/>
        </t:params>
        <t:code-block>
          <t:let>
            <t:pattern>
              <t:variable name="kind"/>
              <t:variable name="depth"/>
            </t:pattern>
            <tpl:topic-fields>
              <t:variable name="it"/>
            </tpl:topic-fields>
          </t:let>
          <t:if>
            <t:test>
              <op:eq>
                <t:method name="at">
                  <t:variable name="it"/>
                  <t:string>label</t:string>
                  <t:arg name="default"><t:literal>none</t:literal></t:arg>
                </t:method>
                <t:label name="dita:index-title"/>
              </op:eq>
            </t:test>
            <t:then>
              <t:method name="at">
                <t:variable name="heading-styles"/>
                <t:string>index</t:string>
                <t:arg name="default"><t:dictionary/></t:arg>
              </t:method>
            </t:then>
            <t:else>
              <t:if>
                <t:test>
                  <op:eq>
                    <t:variable name="kind"/>
                    <t:string>topic</t:string>
                  </op:eq>
                </t:test>
                <t:then>
                  <t:method name="at">
                    <t:field name="topics">
                      <t:variable name="heading-styles"/>
                    </t:field>
                    <op:subtract>
                      <t:variable name="depth"/>
                      <t:literal>1</t:literal>
                    </op:subtract>
                    <t:arg name="default"><t:dictionary/></t:arg>
                  </t:method>
                </t:then>
                <t:else>
                  <t:method name="at">
                    <t:variable name="heading-styles"/>
                    <t:variable name="kind"/>
                    <t:arg name="default"><t:dictionary/></t:arg>
                  </t:method>
                </t:else>
              </t:if>
            </t:else>
          </t:if>
        </t:code-block>
      </t:let>
    </t:group>
    <t:group>
      <t:comment>Set the style of a title.</t:comment>
      <t:let name="styled-title">
        <t:params>
          <t:param name="style"/>
          <t:param name="it"/>
        </t:params>
        <std:block break="true">
          <t:spread>
            <t:method name="at">
              <t:variable name="style"/>
              <t:string>space</t:string>
              <t:arg name="default"><t:dictionary/></t:arg>
            </t:method>
          </t:spread>
          <t:arg name="sticky"><t:literal>true</t:literal></t:arg>
          <std:pad>
            <t:arg name="left">
              <t:method name="at">
                <t:variable name="style"/>
                <t:string>indent</t:string>
                <t:arg name="default"><t:length>0pt</t:length></t:arg>
              </t:method>
            </t:arg>
            <t:code-block>
              <t:set>
                <std:text>
                  <t:spread>
                    <t:method name="at">
                      <t:variable name="style"/>
                      <t:string>text</t:string>
                      <t:arg name="default"><t:dictionary/></t:arg>
                    </t:method>
                  </t:spread>
                </std:text>
              </t:set>
              <t:set>
                <std:align>
                  <t:method name="at">
                    <t:variable name="style"/>
                    <t:string>align</t:string>
                    <t:arg name="default"><t:variable name="start"/></t:arg>
                  </t:method>
                </std:align>
              </t:set>
              <t:set>
                <std:block>
                  <t:arg name="width"><t:length>100%</t:length></t:arg>
                  <t:spread>
                    <t:method name="at">
                      <t:variable name="style"/>
                      <t:string>block</t:string>
                      <t:arg name="default"><t:dictionary/></t:arg>
                    </t:method>
                  </t:spread>
                </std:block>
              </t:set>
              <t:call>
                <t:method name="at">
                  <t:variable name="style"/>
                  <t:string>draw</t:string>
                  <t:arg name="default">
                    <t:function>
                      <t:params>
                        <t:param name="it"/>
                      </t:params>
                      <t:variable name="it"/>
                    </t:function>
                  </t:arg>
                </t:method>
                <t:variable name="it"/>
              </t:call>
            </t:code-block>
          </std:pad>
        </std:block>
      </t:let>
    </t:group>
  </xsl:variable>

  <xsl:variable name="toc-entry-function" as="element(t:group)">
    <t:group>
      <t:comment>Set the style of an entry in a table of contents.</t:comment>
      <t:let name="toc-entry">
        <t:params>
          <t:param name="styles"/>
          <t:param name="it"/>
        </t:params>
        <t:code-block>
          <t:let>
            <t:pattern>
              <t:variable name="kind"/>
              <t:variable name="depth"/>
            </t:pattern>
            <tpl:topic-fields>
              <t:field name="element">
                <t:variable name="it"/>
              </t:field>
            </tpl:topic-fields>
          </t:let>
          <t:let name="style">
            <t:if>
              <t:test>
                <op:eq>
                  <t:variable name="kind"/>
                  <t:string>topic</t:string>
                </op:eq>
              </t:test>
              <t:then>
                <t:let name="topics">
                  <t:method name="at">
                    <t:variable name="styles"/>
                    <t:string>topics</t:string>
                    <t:arg name="default">
                      <t:array>
                        <t:dictionary/>
                      </t:array>
                    </t:arg>
                  </t:method>
                </t:let>
                <t:method name="at">
                  <t:variable name="topics"/>
                  <op:subtract>
                    <std:calc.min>
                      <t:variable name="depth"/>
                      <t:method name="len">
                        <t:variable name="topics"/>
                      </t:method>
                    </std:calc.min>
                    <t:literal>1</t:literal>
                  </op:subtract>
                </t:method>
              </t:then>
              <t:else>
                <t:method name="at">
                  <t:variable name="styles"/>
                  <t:variable name="kind"/>
                  <t:arg name="default"><t:dictionary/></t:arg>
                </t:method>
              </t:else>
            </t:if>
          </t:let>
          <t:set>
            <std:text>
              <t:spread>
                <t:method name="at">
                  <t:variable name="style"/>
                  <t:string>text</t:string>
                  <t:arg name="default"><t:dictionary/></t:arg>
                </t:method>
              </t:spread>
            </std:text>
          </t:set>
          <t:set>
            <std:block>
              <t:spread>
                <t:method name="at">
                  <t:variable name="style"/>
                  <t:string>block</t:string>
                  <t:arg name="default"><t:dictionary/></t:arg>
                </t:method>
              </t:spread>
            </std:block>
          </t:set>
          <std:pad>
            <t:arg name="left">
              <t:method name="at">
                <t:variable name="style"/>
                <t:string>indent</t:string>
                <t:arg name="default"><t:length>0pt</t:length></t:arg>
              </t:method>
            </t:arg>
            <t:variable name="it"/>
          </std:pad>
        </t:code-block>
      </t:let>
    </t:group>
  </xsl:variable>

  <!--
    Default title page with the font of titles, for a theme that has no styles for the cover. It is a function without a
    name, because a named function would call itself, not the title-page function of base.typ.
  -->
  <xsl:variable name="default-title-page" as="element(t:group)">
    <t:group>
      <t:let name="title-page">
        <t:function>
          <t:params>
            <t:param name="fields" spread="true"/>
          </t:params>
          <t:code-block>
            <t:set>
              <std:text>
                <t:arg name="font"><t:variable name="title-font"/></t:arg>
              </std:text>
            </t:set>
            <tpl:title-page>
              <t:spread><t:variable name="fields"/></t:spread>
            </tpl:title-page>
          </t:code-block>
        </t:function>
      </t:let>
    </t:group>
  </xsl:variable>

</xsl:stylesheet>
