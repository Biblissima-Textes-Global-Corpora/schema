<?xml version="1.0" encoding="UTF-8"?>
<!--
  Panels of the demo reader: metadata, what the text contains (counts and jumps) and the outline.
  Imports reader.xsl (the text and its entries) and wraps them:
    .tx-meta  .tx-feat  .tx-toc  .tx-text  .tx-rail
  A site that only wants the text uses reader.xsl alone.
-->
<xsl:stylesheet version="3.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xpath-default-namespace="http://www.tei-c.org/ns/1.0"
  exclude-result-prefixes="xs">

  <xsl:import href="reader.xsl"/>
  <xsl:output method="html" html-version="5" indent="no" encoding="UTF-8"/>

  <xsl:param name="toc-max" select="600" as="xs:integer"/>

  <xsl:template match="/TEI">
    <div class="tx-doc" data-genre="{$genre}" data-lang="{(text/@xml:lang, //profileDesc//language/@ident, 'und')[1]}">
      <xsl:call-template name="meta"/>
      <xsl:call-template name="features"/>
      <xsl:call-template name="toc"/>
      <xsl:call-template name="text-block"/>
      <xsl:call-template name="rail-block"/>
    </div>
  </xsl:template>

  <!-- ===================================================================== header panels -->
  <xsl:template name="meta">
    <dl class="tx-meta bt-meta">
      <xsl:for-each select="teiHeader/fileDesc/titleStmt/title[1]"><dt>Title</dt><dd><xsl:value-of select="normalize-space(.)"/></dd></xsl:for-each>
      <xsl:for-each select="teiHeader/fileDesc/titleStmt/author[1]"><dt>Author</dt><dd><xsl:value-of select="normalize-space(.)"/></dd></xsl:for-each>
      <xsl:for-each select="teiHeader/fileDesc/titleStmt/editor"><dt>Editor</dt><dd><xsl:value-of select="normalize-space(.)"/></dd></xsl:for-each>
      <xsl:for-each select="teiHeader/fileDesc/titleStmt/respStmt">
        <dt><xsl:value-of select="(resp/normalize-space(.), 'Contributor')[1]"/></dt><dd><xsl:value-of select="string-join(name/normalize-space(.), ', ')"/></dd>
      </xsl:for-each>
      <xsl:for-each select="teiHeader/fileDesc/publicationStmt/publisher[1]"><dt>Publisher</dt><dd><xsl:value-of select="normalize-space(.)"/></dd></xsl:for-each>
      <xsl:for-each select="teiHeader/fileDesc/publicationStmt/availability/licence[1]">
        <dt>Licence</dt>
        <dd><xsl:choose>
          <xsl:when test="@target"><a href="{@target}" rel="noopener"><xsl:value-of select="(normalize-space(.)[. != ''], @target)[1]"/></a></xsl:when>
          <xsl:otherwise><xsl:value-of select="normalize-space(.)"/></xsl:otherwise>
        </xsl:choose></dd>
      </xsl:for-each>
      <xsl:for-each select="teiHeader/fileDesc/sourceDesc/bibl[1]">
        <dt>Source</dt><dd><xsl:value-of select="string-join(distinct-values(*[not(self::ref)]/normalize-space(.)[. != '']), ', ')"/></dd>
      </xsl:for-each>
      <xsl:for-each select="teiHeader/profileDesc/langUsage/language[1]"><dt>Language</dt><dd><xsl:value-of select="@ident"/></dd></xsl:for-each>
      <xsl:for-each select="teiHeader/encodingDesc/editorialDecl/p[starts-with(normalize-space(.), 'Variants:')]">
        <dt>Manuscripts</dt><dd><xsl:value-of select="replace(normalize-space(substring-after(., 'Variants:')), '\.$', '')"/></dd>
      </xsl:for-each>
      <xsl:if test="teiHeader/encodingDesc/refsDecl/citeStructure">
        <dt>Cited by</dt>
        <dd><xsl:value-of select="string-join(distinct-values(teiHeader/encodingDesc/refsDecl//citeStructure/@unit), ' · ')"/></dd>
      </xsl:if>
    </dl>
  </xsl:template>

  <xsl:template name="features">
    <xsl:variable name="t" select="text"/>
    <xsl:variable name="rows" as="element()*">
      <f kind="note"     n="{count($t//note[not(@type = 'apparatus')])}" label="Editorial notes"/>
      <f kind="app"      n="{count($t//note[@type = 'apparatus'])}"    label="Variant readings"/>
      <f kind="corr"     n="{count($t//corr)}"                         label="Corrections"/>
      <f kind="reg"      n="{count($t//reg)}"                          label="Normalisations"/>
      <f kind="expan"    n="{count($t//expan) + count($t//abbr)}"      label="Abbreviations"/>
      <f kind="supplied" n="{count($t//supplied)}"                     label="Supplied text"/>
      <f kind="gap"      n="{count($t//gap)}"                          label="Gaps and lacunae"/>
      <f kind="unclear"  n="{count($t//unclear)}"                      label="Unclear readings"/>
      <f kind="add"      n="{count($t//add)}"                          label="Additions"/>
      <f kind="del"      n="{count($t//del) + count($t//surplus)}"     label="Deletions"/>
      <f kind="stage"    n="{count($t//stage)}"                        label="Stage directions"/>
    </xsl:variable>
    <div class="tx-feat" role="group" aria-label="Annotations in this text">
      <xsl:for-each select="$rows[xs:integer(@n) gt 0]">
        <xsl:call-template name="feat-item"><xsl:with-param name="kind" select="string(@kind)"/><xsl:with-param name="label" select="string(@label)"/><xsl:with-param name="n" select="xs:integer(@n)"/></xsl:call-template>
      </xsl:for-each>
      <xsl:variable name="speakers" select="count($t//speaker)"/>
      <xsl:if test="$speakers gt 0">
        <xsl:call-template name="feat-item"><xsl:with-param name="kind" select="'speaker'"/>
          <xsl:with-param name="label" select="concat('Speeches (', count(distinct-values($t//speaker/normalize-space(.))), ' speakers)')"/><xsl:with-param name="n" select="$speakers"/></xsl:call-template>
      </xsl:if>
      <xsl:if test="count($t//pb[@n] | $t//cb[@n]) gt 0">
        <xsl:call-template name="feat-item"><xsl:with-param name="kind" select="'pb'"/><xsl:with-param name="label" select="'Pages and columns'"/><xsl:with-param name="n" select="count($t//pb[@n] | $t//cb[@n])"/></xsl:call-template>
      </xsl:if>
    </div>
    <xsl:if test="count($t//lb) gt 0">
      <label class="tx-lbswitch"><input type="checkbox" id="tx-lb" data-lb="{if ($genre = 'manuscript') then 1 else 0}"/> Break lines as in the source (<xsl:value-of select="format-number(count($t//lb), '#,##0')"/>)</label>
    </xsl:if>
  </xsl:template>

  <xsl:template name="feat-item">
    <xsl:param name="kind"/><xsl:param name="label"/><xsl:param name="n"/>
    <div class="tx-feat__item tx-feat__item--{$kind}" data-kind="{$kind}" data-n="{$n}">
      <span class="tx-sw"/><span class="tx-feat__l"><xsl:value-of select="$label"/></span>
      <span class="tx-feat__pos" aria-live="polite"><xsl:value-of select="format-number($n, '#,##0')"/></span>
      <button type="button" class="tx-feat__go" data-go="-1" aria-label="Previous: {$label}" title="Previous">‹</button>
      <button type="button" class="tx-feat__go" data-go="1" aria-label="Next: {$label}" title="Next">›</button>
    </div>
  </xsl:template>

  <!-- table of contents: the divisions that have a heading or a label, three levels below the edition (the edition div is not a level) -->
  <xsl:template name="toc">
    <xsl:variable name="entries" select="text/body//div[not(@type = 'edition')][head or @n or @subtype][count(ancestor::div[not(@type = 'edition')]) le 2]"/>
    <nav class="tx-toc" aria-label="Contents">
      <xsl:if test="empty($entries)"><xsl:attribute name="hidden" select="'hidden'"/></xsl:if>
      <ol>
        <xsl:for-each select="subsequence($entries, 1, $toc-max)">
          <li class="tx-toc__d{1 + count(ancestor::div[not(@type = 'edition')])}">
            <a href="#d-{generate-id(.)}"><xsl:call-template name="toc-label"/></a>
          </li>
        </xsl:for-each>
        <xsl:if test="count($entries) gt $toc-max"><li class="tx-toc__more">… <xsl:value-of select="count($entries) - $toc-max"/> more</li></xsl:if>
      </ol>
    </nav>
  </xsl:template>

  <!-- the same kind of label for every division: "type n", plus the heading when there is one -->
  <xsl:template name="toc-label">
    <xsl:variable name="kind" select="string-join((@subtype, @type)[. != '' and not(. = ('textpart', 'edition'))][1 to 1], '')"/>
    <xsl:variable name="n" select="string(@n[not(. = ('text', 'body', 'main'))])"/>
    <xsl:variable name="struct" select="if ($n != '' and $kind != '' and starts-with($n, $kind)) then $n else normalize-space(concat($kind, ' ', $n))"/>
    <xsl:variable name="h" select="normalize-space(string-join(head[1]//text()[not(ancestor::note)], ''))"/>
    <xsl:variable name="h-short" select="if (string-length($h) gt 48) then concat(substring($h, 1, 46), '…') else $h"/>
    <xsl:value-of select="if ($h != '' and $struct != '' and $n != '') then concat($struct, ' · ', $h-short)
                          else if ($h != '') then $h-short
                          else $struct"/>
  </xsl:template>

</xsl:stylesheet>
