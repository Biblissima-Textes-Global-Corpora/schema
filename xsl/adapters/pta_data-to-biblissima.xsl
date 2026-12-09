<?xml version="1.0" encoding="UTF-8"?>
<!-- Adapter: pta_data -> Biblissima profile. Generic rules live in ../common/normalize.xsl; header lists of people, places and organisations become notes (../modules/lists-to-notes.xsl). app/rdg keep the main reading; the editors listed in sourceDesc are in respStmt. -->
<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="tei">
  <xsl:import href="../common/normalize.xsl"/>
  <xsl:import href="../modules/lists-to-notes.xsl"/>
</xsl:stylesheet>
