<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:code="com.elovirta.typst.code"
                xmlns:type="com.elovirta.typst.type"
                xmlns:op="com.elovirta.typst.operator"
                xmlns:foundations="com.elovirta.typst.foundations"
                xmlns:text="com.elovirta.typst.text"
                xmlns:layout="com.elovirta.typst.layout"
                xmlns:tpl="com.elovirta.typst.template">

  <!-- Typst functions that are the same in all templates. A template has only those that it uses. -->

  <xsl:variable name="indented-function" as="element(code:group)">
    <code:group>
      <code:comment>Indent a block. The outer block has only the spacing that rules set, not the background and the borders.</code:comment>
      <code:let name="indented">
        <code:parameters>
          <code:parameter name="padding" spread="true"/>
          <code:parameter name="body"/>
        </code:parameters>
        <layout:block break-items="true">
          <code:argument name="width"><type:ratio>100%</type:ratio></code:argument>
          <code:argument name="fill"><type:none/></code:argument>
          <code:argument name="stroke"><type:none/></code:argument>
          <code:argument name="inset">
            <code:method name="named">
              <code:variable name="padding"/>
            </code:method>
          </code:argument>
          <code:argument><code:variable name="body"/></code:argument>
        </layout:block>
      </code:let>
    </code:group>
  </xsl:variable>

  <xsl:variable name="margin-block-function" as="element(code:group)">
    <code:group>
      <code:comment>Content of a header or a footer. The padding is relative to the text area, so negative values extend it.</code:comment>
      <code:let name="margin-block">
        <code:parameters>
          <code:parameter name="position"/>
          <code:parameter name="padding" spread="true"/>
          <code:parameter name="body"/>
        </code:parameters>
        <layout:block break-items="true">
          <code:argument name="width"><type:ratio>100%</type:ratio></code:argument>
          <code:argument name="height"><type:ratio>100%</type:ratio></code:argument>
          <code:argument>
            <layout:align>
              <code:argument><code:variable name="position"/></code:argument>
              <code:argument>
                <layout:pad>
                  <code:argument spread="true"><code:variable name="padding"/></code:argument>
                  <code:argument><code:variable name="body"/></code:argument>
                </layout:pad>
              </code:argument>
            </layout:align>
          </code:argument>
        </layout:block>
      </code:let>
    </code:group>
  </xsl:variable>

  <!-- Requires the heading-styles variable. -->
  <xsl:variable name="title-functions" as="element(code:group)+">
    <code:group>
      <code:let name="heading-style">
        <code:parameters>
          <code:parameter name="it"/>
        </code:parameters>
        <code:block>
          <code:let>
            <code:pattern>
              <code:variable name="kind"/>
              <code:variable name="depth"/>
            </code:pattern>
            <tpl:topic-fields>
              <code:argument><code:variable name="it"/></code:argument>
            </tpl:topic-fields>
          </code:let>
          <code:if>
            <code:test>
              <op:eq>
                <code:method name="at">
                  <code:variable name="it"/>
                  <code:argument><type:str>label</type:str></code:argument>
                  <code:argument name="default"><type:none/></code:argument>
                </code:method>
                <type:label>dita:index-title</type:label>
              </op:eq>
            </code:test>
            <code:then>
              <code:method name="at">
                <code:variable name="heading-styles"/>
                <code:argument><type:str>index</type:str></code:argument>
                <code:argument name="default"><type:dictionary/></code:argument>
              </code:method>
            </code:then>
            <code:else>
              <code:if>
                <code:test>
                  <op:eq>
                    <code:variable name="kind"/>
                    <type:str>topic</type:str>
                  </op:eq>
                </code:test>
                <code:then>
                  <code:method name="at">
                    <code:field name="topics">
                      <code:variable name="heading-styles"/>
                    </code:field>
                    <code:argument>
                      <op:subtract>
                        <code:variable name="depth"/>
                        <type:int>1</type:int>
                      </op:subtract>
                    </code:argument>
                    <code:argument name="default"><type:dictionary/></code:argument>
                  </code:method>
                </code:then>
                <code:else>
                  <code:method name="at">
                    <code:variable name="heading-styles"/>
                    <code:argument><code:variable name="kind"/></code:argument>
                    <code:argument name="default"><type:dictionary/></code:argument>
                  </code:method>
                </code:else>
              </code:if>
            </code:else>
          </code:if>
        </code:block>
      </code:let>
    </code:group>
    <code:group>
      <code:comment>Set the style of a title.</code:comment>
      <code:let name="styled-title">
        <code:parameters>
          <code:parameter name="style"/>
          <code:parameter name="it"/>
        </code:parameters>
        <layout:block break-items="true">
          <code:argument spread="true">
            <code:method name="at">
              <code:variable name="style"/>
              <code:argument><type:str>space</type:str></code:argument>
              <code:argument name="default"><type:dictionary/></code:argument>
            </code:method>
          </code:argument>
          <code:argument name="sticky"><type:bool>true</type:bool></code:argument>
          <code:argument>
            <layout:pad>
              <code:argument name="left">
                <code:method name="at">
                  <code:variable name="style"/>
                  <code:argument><type:str>indent</type:str></code:argument>
                  <code:argument name="default"><type:length>0pt</type:length></code:argument>
                </code:method>
              </code:argument>
              <code:argument>
                <code:block>
                  <code:set>
                    <text:text>
                      <code:argument spread="true">
                        <code:method name="at">
                          <code:variable name="style"/>
                          <code:argument><type:str>text</type:str></code:argument>
                          <code:argument name="default"><type:dictionary/></code:argument>
                        </code:method>
                      </code:argument>
                    </text:text>
                  </code:set>
                  <code:set>
                    <layout:align>
                      <code:argument>
                        <code:method name="at">
                          <code:variable name="style"/>
                          <code:argument><type:str>align</type:str></code:argument>
                          <code:argument name="default"><code:variable name="start"/></code:argument>
                        </code:method>
                      </code:argument>
                    </layout:align>
                  </code:set>
                  <code:set>
                    <layout:block>
                      <code:argument name="width"><type:ratio>100%</type:ratio></code:argument>
                      <code:argument spread="true">
                        <code:method name="at">
                          <code:variable name="style"/>
                          <code:argument><type:str>block</type:str></code:argument>
                          <code:argument name="default"><type:dictionary/></code:argument>
                        </code:method>
                      </code:argument>
                    </layout:block>
                  </code:set>
                  <code:call>
                    <code:method name="at">
                      <code:variable name="style"/>
                      <code:argument><type:str>draw</type:str></code:argument>
                      <code:argument name="default">
                        <code:function>
                          <code:parameter name="it"/>
                          <code:variable name="it"/>
                        </code:function>
                      </code:argument>
                    </code:method>
                    <code:argument><code:variable name="it"/></code:argument>
                  </code:call>
                </code:block>
              </code:argument>
            </layout:pad>
          </code:argument>
        </layout:block>
      </code:let>
    </code:group>
  </xsl:variable>

  <xsl:variable name="toc-entry-function" as="element(code:group)">
    <code:group>
      <code:comment>Set the style of an entry in a table of contents.</code:comment>
      <code:let name="toc-entry">
        <code:parameters>
          <code:parameter name="styles"/>
          <code:parameter name="it"/>
        </code:parameters>
        <code:block>
          <code:let>
            <code:pattern>
              <code:variable name="kind"/>
              <code:variable name="depth"/>
            </code:pattern>
            <tpl:topic-fields>
              <code:argument>
                <code:field name="element">
                  <code:variable name="it"/>
                </code:field>
              </code:argument>
            </tpl:topic-fields>
          </code:let>
          <code:let name="style">
            <code:if>
              <code:test>
                <op:eq>
                  <code:variable name="kind"/>
                  <type:str>topic</type:str>
                </op:eq>
              </code:test>
              <code:then>
                <code:let name="topics">
                  <code:method name="at">
                    <code:variable name="styles"/>
                    <code:argument><type:str>topics</type:str></code:argument>
                    <code:argument name="default">
                      <type:array>
                        <type:dictionary/>
                      </type:array>
                    </code:argument>
                  </code:method>
                </code:let>
                <code:method name="at">
                  <code:variable name="topics"/>
                  <code:argument>
                    <op:subtract>
                      <foundations:calc.min>
                        <code:argument><code:variable name="depth"/></code:argument>
                        <code:argument>
                          <code:method name="len">
                            <code:variable name="topics"/>
                          </code:method>
                        </code:argument>
                      </foundations:calc.min>
                      <type:int>1</type:int>
                    </op:subtract>
                  </code:argument>
                </code:method>
              </code:then>
              <code:else>
                <code:method name="at">
                  <code:variable name="styles"/>
                  <code:argument><code:variable name="kind"/></code:argument>
                  <code:argument name="default"><type:dictionary/></code:argument>
                </code:method>
              </code:else>
            </code:if>
          </code:let>
          <code:set>
            <text:text>
              <code:argument spread="true">
                <code:method name="at">
                  <code:variable name="style"/>
                  <code:argument><type:str>text</type:str></code:argument>
                  <code:argument name="default"><type:dictionary/></code:argument>
                </code:method>
              </code:argument>
            </text:text>
          </code:set>
          <code:set>
            <layout:block>
              <code:argument spread="true">
                <code:method name="at">
                  <code:variable name="style"/>
                  <code:argument><type:str>block</type:str></code:argument>
                  <code:argument name="default"><type:dictionary/></code:argument>
                </code:method>
              </code:argument>
            </layout:block>
          </code:set>
          <layout:pad>
            <code:argument name="left">
              <code:method name="at">
                <code:variable name="style"/>
                <code:argument><type:str>indent</type:str></code:argument>
                <code:argument name="default"><type:length>0pt</type:length></code:argument>
              </code:method>
            </code:argument>
            <code:argument><code:variable name="it"/></code:argument>
          </layout:pad>
        </code:block>
      </code:let>
    </code:group>
  </xsl:variable>

  <!--
    Default title page with the font of titles, for a theme that has no styles for the cover. It is a function without a
    name, because a named function would call itself, not the title-page function of base.typ.
  -->
  <xsl:variable name="default-title-page" as="element(code:group)">
    <code:group>
      <code:let name="title-page">
        <code:function>
          <code:parameter name="fields" spread="true"/>
          <code:block>
            <code:set>
              <text:text>
                <code:argument name="font"><code:variable name="title-font"/></code:argument>
              </text:text>
            </code:set>
            <tpl:title-page>
              <code:argument spread="true"><code:variable name="fields"/></code:argument>
            </tpl:title-page>
          </code:block>
        </code:function>
      </code:let>
    </code:group>
  </xsl:variable>

</xsl:stylesheet>
