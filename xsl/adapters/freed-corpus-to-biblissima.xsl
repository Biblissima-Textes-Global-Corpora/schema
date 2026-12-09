<?xml version="1.0" encoding="UTF-8"?>
<!-- Adapter: freed-corpus -> Biblissima profile. Files declare no language: the corpus is Ancient Greek (grc). -->
<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="tei">
  <xsl:import href="../common/normalize.xsl"/>
  <xsl:import href="../modules/lists-to-notes.xsl"/>
  <xsl:param name="default-lang" select="'grc'"/>
</xsl:stylesheet>
