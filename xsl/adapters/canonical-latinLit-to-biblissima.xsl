<?xml version="1.0" encoding="UTF-8"?>
<!-- Adapter: canonical-latinLit -> Biblissima profile. Generic rules live in ../common/normalize.xsl. -->
<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="tei">
  <xsl:import href="../common/normalize.xsl"/>
  <xsl:import href="../modules/lists-to-notes.xsl"/>
  <!-- README: "licensed under a Creative Commons Attribution-ShareAlike 4.0 International License" -->
  <xsl:param name="licence-target" select="'https://creativecommons.org/licenses/by-sa/4.0/'"/>
  <xsl:param name="licence-label" select="'CC BY-SA 4.0'"/>
  <!-- Perseus nests the expansion inside the abbreviation: <abbr>fabulatu's<expan><ex>fabulatus es</ex></expan></abbr>.
       A duet keeps one reading, so only the expansion is kept (its own tag, <expan>). -->
  <xsl:template match="tei:abbr[tei:expan]"><xsl:apply-templates select="tei:expan"/></xsl:template>
</xsl:stylesheet>
