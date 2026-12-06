<?xml version="1.0" encoding="UTF-8"?>
<!--
  Adapter: Wauchier (Edition du Li Seint Confessor) -> Biblissima profile.
  - app/lem/rdg: only the main reading (lem) is kept (apparatus is deferred, see choice editorial.app); done in common.
  - choice/orig|reg and choice/abbr|expan are kept; choice@ana (syntactic annotations) is dropped.
  - said -> quote type=direct (common); pc is unwrapped (tokens are off).
  - particDesc/listPerson is not carried over: people are described next to their mention (choice names.note).
-->
<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="tei">
  <xsl:import href="../common/normalize.xsl"/>
  <xsl:param name="default-lang" select="'fro'"/>
</xsl:stylesheet>
