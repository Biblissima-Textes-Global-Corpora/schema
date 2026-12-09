<?xml version="1.0" encoding="UTF-8"?>
<!-- Adapter: digiliblt -> Biblissima profile. Generic rules live in ../common/normalize.xsl; header lists of people, places and organisations become notes (../modules/lists-to-notes.xsl). Files carry a cRefPattern that is converted to citeStructure; when it selects nothing, levels follow the divisions that have @n. -->
<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="tei">
  <xsl:import href="../common/normalize.xsl"/>
  <xsl:import href="../modules/lists-to-notes.xsl"/>
  <xsl:param name="default-lang" select="'la'"/>
  <!-- the OCR source writes each unreadable character as a full stop: a run of three or more is a gap -->
  <xsl:template match="text()[matches(., '\.{3,}')]">
    <xsl:analyze-string select="." regex="\.{{4,}}">
      <xsl:matching-substring><gap reason="illegible" unit="chars" quantity="{string-length(.)}"/></xsl:matching-substring>
      <xsl:non-matching-substring><xsl:value-of select="."/></xsl:non-matching-substring>
    </xsl:analyze-string>
  </xsl:template>
</xsl:stylesheet>
