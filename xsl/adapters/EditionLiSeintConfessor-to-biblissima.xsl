<?xml version="1.0" encoding="UTF-8"?>
<!--
  Adapter: Wauchier (Edition du Li Seint Confessor) -> Biblissima profile.
  - app/lem/rdg: only the main reading (lem) is kept (apparatus is deferred, see choice editorial.app); done in common.
  - choice/orig|reg and choice/abbr|expan are kept; choice@ana (syntactic annotations) is dropped.
  - said -> quote type=direct (common); pc is unwrapped (tokens are off).
  - corr/@type: Ariane Pinche writes an editor's proposal as corr with a type. corr[@type=del] holds text the editor removes: it is
    kept as text but marked surplus (Leiden {abc}), or del with corr-del=del, so a plain-text export no longer reads it.
    corr[@type=add] holds letters the editor adds: supplied reason=omitted (Leiden <abc>). Inside a choice (sic + corr) it stays a corr.
  - particDesc/listPerson becomes notes next to the first mention of each person or place (modules/lists-to-notes.xsl, choice names.note).
-->
<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:tei="http://www.tei-c.org/ns/1.0" xmlns="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="tei">
  <xsl:import href="../common/normalize.xsl"/>
  <xsl:import href="../modules/lists-to-notes.xsl"/>
  <xsl:param name="default-lang" select="'fro'"/>
  <!-- what an editor's removal (corr type=del) becomes: 'surplus' (text the editor takes out) or 'del' -->
  <xsl:param name="corr-del" select="'surplus'"/>
  <!-- what an editor's addition (corr type=add) becomes: 'supplied' (omitted by the source) or 'corr' (unchanged) -->
  <xsl:param name="corr-add" select="'supplied'"/>

  <xsl:template match="tei:corr[@type = 'del'][not(parent::tei:choice)]">
    <xsl:element name="{if ($corr-del = 'del') then 'del' else 'surplus'}" namespace="http://www.tei-c.org/ns/1.0"><xsl:apply-templates select="node()"/></xsl:element>
  </xsl:template>
  <xsl:template match="tei:corr[@type = 'add'][not(parent::tei:choice)][$corr-add = 'supplied']">
    <supplied reason="omitted"><xsl:apply-templates select="node()"/></supplied>
  </xsl:template>
</xsl:stylesheet>
