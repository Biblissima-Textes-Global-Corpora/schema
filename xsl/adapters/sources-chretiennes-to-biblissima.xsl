<?xml version="1.0" encoding="UTF-8"?>
<!-- Adapter: sources-chretiennes -> Biblissima profile. Generic rules live in ../common/normalize.xsl. -->
<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="tei">
  <xsl:import href="../common/normalize.xsl"/>
  <xsl:import href="../modules/lists-to-notes.xsl"/>
  <!-- README: "distributed under an open license (CC-BY)": version 4.0 is assumed, to be confirmed by the repo owners. -->
  <xsl:param name="licence-target" select="'https://creativecommons.org/licenses/by/4.0/'"/>
  <xsl:param name="licence-label" select="'CC BY'"/>
</xsl:stylesheet>
