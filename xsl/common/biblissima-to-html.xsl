<?xml version="1.0" encoding="UTF-8"?>
<!--
  Biblissima profile TEI -> HTML5.
  Emits semantic markup with classes and data-* hooks ONLY. All styling is in css/ (never inline here).
  Params: css (comma-separated stylesheet hrefs, default "css/biblissima.css"), theme (class on <body>).
  Readings: the main reading (reg, expan, corr) is shown; orig/abbr/sic are kept as .alt for hover/print.
-->
<xsl:stylesheet version="3.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:tei="http://www.tei-c.org/ns/1.0"
  xmlns="http://www.w3.org/1999/xhtml"
  exclude-result-prefixes="xs tei">

  <xsl:output method="html" html-version="5" indent="no" encoding="UTF-8"/>
  <xsl:param name="css" select="'css/biblissima.css'"/>
  <xsl:param name="theme" select="'prose'"/>
  <xsl:strip-space elements="tei:div tei:lg tei:sp tei:titleStmt tei:fileDesc tei:teiHeader"/>

  <xsl:template match="/tei:TEI">
    <xsl:variable name="lang" select="tei:text/tei:body/tei:div[1]/@xml:lang"/>
    <html lang="{$lang}">
      <head>
        <meta charset="utf-8"/>
        <meta name="viewport" content="width=device-width, initial-scale=1"/>
        <title><xsl:value-of select="tei:teiHeader/tei:fileDesc/tei:titleStmt/tei:title"/></title>
        <xsl:for-each select="tokenize($css, ',')"><link rel="stylesheet" href="{normalize-space(.)}"/></xsl:for-each>
      </head>
      <body class="tei theme-{$theme}">
        <article class="document">
          <xsl:apply-templates select="tei:teiHeader"/>
          <main class="edition" lang="{$lang}"><xsl:apply-templates select="tei:text/tei:body/tei:div/node()"/></main>
        </article>
      </body>
    </html>
  </xsl:template>

  <!-- ============================================================ header card -->
  <xsl:template match="tei:teiHeader">
    <header class="doc-header">
      <h1 class="doc-title"><xsl:value-of select="tei:fileDesc/tei:titleStmt/tei:title"/></h1>
      <xsl:if test="normalize-space(tei:fileDesc/tei:titleStmt/tei:author)"><p class="doc-author"><xsl:value-of select="tei:fileDesc/tei:titleStmt/tei:author"/></p></xsl:if>
      <dl class="doc-meta">
        <xsl:for-each select="tei:fileDesc/tei:titleStmt/tei:editor[normalize-space()]"><dt>Editor</dt><dd><xsl:value-of select="."/></dd></xsl:for-each>
        <!-- credits grouped by the controlled resp/@key, so 19 respStmt become a few lines -->
        <xsl:for-each-group select="tei:fileDesc/tei:titleStmt/tei:respStmt" group-by="tei:resp/@key">
          <dt class="resp resp-{current-grouping-key()}"><xsl:value-of select="current-grouping-key()"/></dt>
          <dd><xsl:value-of select="string-join(distinct-values(current-group()/tei:name/normalize-space(.)), ', ')"/></dd>
        </xsl:for-each-group>
        <xsl:for-each select="tei:fileDesc/tei:sourceDesc/tei:bibl[tei:title]">
          <dt>Source</dt>
          <dd><xsl:value-of select="string-join((tei:author, tei:title, tei:editor, tei:date)[normalize-space()], ', ')"/></dd>
        </xsl:for-each>
        <xsl:for-each select="tei:fileDesc/tei:sourceDesc/tei:msDesc/tei:msIdentifier">
          <dt>Witness</dt>
          <dd><xsl:value-of select="string-join((tei:settlement, tei:repository, tei:idno)[normalize-space()], ', ')"/></dd>
        </xsl:for-each>
        <xsl:for-each select="tei:fileDesc/tei:publicationStmt/tei:availability/tei:licence[@target]">
          <dt>Licence</dt><dd><a href="{@target}"><xsl:value-of select="(text()[normalize-space()], @target)[1]"/></a></dd>
        </xsl:for-each>
      </dl>
    </header>
  </xsl:template>

  <!-- ============================================================ structure -->
  <xsl:template match="tei:div">
    <xsl:variable name="depth" select="count(ancestor::tei:div)"/>
    <section class="div" data-type="{@type}">
      <xsl:if test="@subtype"><xsl:attribute name="data-subtype" select="@subtype"/></xsl:if>
      <xsl:if test="@n"><xsl:attribute name="data-n" select="@n"/></xsl:if>
      <xsl:if test="@xml:lang"><xsl:attribute name="lang" select="@xml:lang"/></xsl:if>
      <xsl:apply-templates/>
    </section>
  </xsl:template>
  <xsl:template match="tei:head">
    <xsl:variable name="d" select="min((count(ancestor::tei:div), 5))"/>
    <xsl:element name="h{$d + 1}"><xsl:attribute name="class" select="'head'"/><xsl:apply-templates/></xsl:element>
  </xsl:template>
  <xsl:template match="tei:p"><p><xsl:call-template name="n"/><xsl:apply-templates/></p></xsl:template>
  <xsl:template match="tei:ab"><p class="ab"><xsl:if test="@type"><xsl:attribute name="data-type" select="@type"/></xsl:if><xsl:apply-templates/></p></xsl:template>
  <xsl:template match="tei:trailer"><p class="trailer"><xsl:apply-templates/></p></xsl:template>
  <xsl:template match="tei:lg"><div class="lg"><xsl:if test="@type"><xsl:attribute name="data-type" select="@type"/></xsl:if><xsl:apply-templates/></div></xsl:template>
  <xsl:template match="tei:l"><div class="l"><xsl:call-template name="n"/><xsl:apply-templates/></div></xsl:template>
  <xsl:template match="tei:sp"><div class="sp"><xsl:apply-templates/></div></xsl:template>
  <xsl:template match="tei:speaker"><span class="speaker"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="tei:stage"><p class="stage"><xsl:apply-templates/></p></xsl:template>
  <xsl:template name="n"><xsl:if test="@n"><xsl:attribute name="data-n" select="@n"/></xsl:if></xsl:template>

  <!-- ============================================================ layout -->
  <xsl:template match="tei:pb"><span class="pb" data-n="{@n}"><xsl:if test="@ed"><xsl:attribute name="data-ed" select="@ed"/></xsl:if></span></xsl:template>
  <xsl:template match="tei:cb"><span class="cb" data-n="{@n}"/></xsl:template>
  <xsl:template match="tei:lb"><br class="lb"><xsl:if test="@n"><xsl:attribute name="data-n" select="@n"/></xsl:if><xsl:if test="@break = 'no'"><xsl:attribute name="data-break" select="'no'"/></xsl:if></br></xsl:template>
  <xsl:template match="tei:milestone"><span class="milestone" data-unit="{@unit}" data-n="{@n}"/></xsl:template>

  <!-- ============================================================ readings -->
  <xsl:template match="tei:choice">
    <span class="choice">
      <xsl:apply-templates select="tei:reg | tei:expan | tei:corr" mode="main"/>
      <xsl:apply-templates select="tei:orig | tei:abbr | tei:sic" mode="alt"/>
    </span>
  </xsl:template>
  <xsl:template match="*" mode="main"><span class="main {local-name()}"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="*" mode="alt"><span class="alt {local-name()}" aria-hidden="true"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="tei:corr | tei:expan"><span class="{local-name()}"><xsl:apply-templates/></span></xsl:template>

  <xsl:template match="tei:supplied"><span class="supplied" data-reason="{@reason}"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="tei:unclear"><span class="unclear"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="tei:gap"><span class="gap" data-reason="{@reason}"><xsl:if test="@quantity"><xsl:attribute name="data-quantity" select="@quantity"/></xsl:if></span></xsl:template>
  <xsl:template match="tei:del"><del class="del"><xsl:apply-templates/></del></xsl:template>
  <xsl:template match="tei:add"><ins class="add"><xsl:if test="@place"><xsl:attribute name="data-place" select="@place"/></xsl:if><xsl:apply-templates/></ins></xsl:template>
  <xsl:template match="tei:surplus"><span class="surplus"><xsl:apply-templates/></span></xsl:template>

  <!-- ============================================================ inline -->
  <xsl:template match="tei:hi"><span class="hi" data-rend="{@rend}"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="tei:quote"><q class="quote"><xsl:if test="@type"><xsl:attribute name="data-type" select="@type"/></xsl:if><xsl:apply-templates/></q></xsl:template>
  <xsl:template match="tei:foreign"><i class="foreign" lang="{@xml:lang}"><xsl:apply-templates/></i></xsl:template>
  <xsl:template match="tei:name">
    <span class="name" data-type="{@type}"><xsl:if test="@ref"><xsl:attribute name="data-ref" select="@ref"/></xsl:if><xsl:apply-templates/></span>
  </xsl:template>
  <xsl:template match="tei:num | tei:date"><span class="{local-name()}"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="tei:ref"><a class="ref"><xsl:if test="@target"><xsl:attribute name="href" select="@target"/></xsl:if><xsl:apply-templates/></a></xsl:template>
  <xsl:template match="tei:seg"><span class="seg" data-type="{@type}"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="tei:note"><span class="note" data-type="{@type}"><xsl:if test="@place"><xsl:attribute name="data-place" select="@place"/></xsl:if><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="tei:note/tei:p"><span class="note-p"><xsl:apply-templates/></span></xsl:template>
</xsl:stylesheet>
