<?xml version="1.0" encoding="UTF-8"?>
<!--
  Reading view of a text adapted to the Biblissima profile.

  Input : TEI conforming to out/biblissima.rng (so only the 76 allowed elements ever occur).
  Output: one HTML fragment <div class="tx-doc"> made of
            .tx-meta  (description list from the header)
            .tx-feat  (what the text contains, one toggle per kind of editorial intervention)
            .tx-toc   (table of contents)
            .tx-text  (the text itself, annotated inline)
            .tx-rail  (side notes: one <aside> per annotation, placed in the margin by reader.js)

  Every annotated element becomes <span class="tx-a tx-a-KIND" data-aside="ID"> in the text and an
  <aside id="ID" class="tx-aside tx-aside-KIND"> in the rail, so the reader can show either.
  Because the profile keeps one reading per duet (sic/corr, orig/reg, abbr/expan), the asides say
  what was done to the text ("corrected", "expanded") but not what the source had.
-->
<xsl:stylesheet version="3.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:tei="http://www.tei-c.org/ns/1.0"
  xpath-default-namespace="http://www.tei-c.org/ns/1.0"
  exclude-result-prefixes="xs tei">

  <xsl:output method="html" html-version="5" indent="no" encoding="UTF-8"/>
  <xsl:strip-space elements="TEI text body div lg sp castList"/>

  <!-- 'manuscript' shows line breaks as lines by default -->
  <xsl:param name="genre" select="'prose'"/>
  <xsl:param name="toc-max" select="160" as="xs:integer"/>

  <xsl:key name="by-id" match="*" use="generate-id()"/>

  <!-- ===================================================================== document -->
  <xsl:template match="/TEI">
    <div class="tx-doc" data-genre="{$genre}" data-lang="{(text/@xml:lang, //profileDesc//language/@ident, 'und')[1]}">
      <xsl:call-template name="meta"/>
      <xsl:call-template name="features"/>
      <xsl:call-template name="toc"/>
      <div class="tx-text" lang="{(text/@xml:lang, 'und')[1]}">
        <xsl:apply-templates select="text/body"/>
      </div>
      <div class="tx-rail" aria-label="Notes">
        <!-- what sits inside a note is shown inside that note, not as a side note of its own -->
        <xsl:apply-templates select="text//(note | add | del | corr | reg | expan | abbr | supplied | gap | unclear | surplus | stage)[not(ancestor::note)]" mode="aside"/>
      </div>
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
      <xsl:if test="teiHeader/encodingDesc/refsDecl/citeStructure">
        <dt>Cited by</dt>
        <dd><xsl:value-of select="string-join(distinct-values(teiHeader/encodingDesc/refsDecl//citeStructure/@unit), ' · ')"/></dd>
      </xsl:if>
    </dl>
  </xsl:template>

  <xsl:template name="features">
    <xsl:variable name="t" select="text"/>
    <xsl:variable name="rows" as="element()*">
      <f kind="note"     n="{count($t//note)}"                         label="Editorial notes"/>
      <f kind="corr"     n="{count($t//corr)}"                         label="Corrections"/>
      <f kind="reg"      n="{count($t//reg)}"                          label="Regularised spellings"/>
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
      <xsl:if test="count($t//pb | $t//cb) gt 0">
        <xsl:call-template name="feat-item"><xsl:with-param name="kind" select="'pb'"/><xsl:with-param name="label" select="'Pages and columns'"/><xsl:with-param name="n" select="count($t//pb | $t//cb)"/></xsl:call-template>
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

  <!-- table of contents: divisions with a heading or a label, two levels below the edition -->
  <xsl:template name="toc">
    <xsl:variable name="entries" select="(text/body//div[not(@type = 'edition')][head or @n or @subtype][count(ancestor::div) le 3])"/>
    <nav class="tx-toc" aria-label="Contents">
      <ol>
        <xsl:for-each select="subsequence($entries, 1, $toc-max)">
          <li class="tx-toc__d{count(ancestor::div)}">
            <a href="#d-{generate-id(.)}"><xsl:call-template name="div-label"/></a>
          </li>
        </xsl:for-each>
        <xsl:if test="count($entries) gt $toc-max"><li class="tx-toc__more">… <xsl:value-of select="count($entries) - $toc-max"/> more</li></xsl:if>
      </ol>
    </nav>
  </xsl:template>

  <xsl:template name="div-label">
    <xsl:choose>
      <xsl:when test="head[1][normalize-space(.)]"><xsl:value-of select="normalize-space(string-join(head[1]//text()[not(ancestor::note)], ''))"/></xsl:when>
      <xsl:otherwise>
        <xsl:value-of select="string-join((@subtype, @type, @n)[. != '' and not(. = ('textpart', 'edition'))][1 to 1], '')"/>
        <xsl:if test="@n"><xsl:text> </xsl:text><xsl:value-of select="@n"/></xsl:if>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- ===================================================================== structure -->
  <xsl:template match="body | div[@type = 'edition']">
    <xsl:apply-templates/>
  </xsl:template>

  <xsl:template match="div">
    <section id="d-{generate-id(.)}" class="tx-div tx-div--{(@subtype, @type, 'x')[1]}">
      <xsl:call-template name="lang-attr"/>
      <xsl:if test="not(head) and (@n or @subtype) and not(@subtype = ('edition'))">
        <h3 class="tx-ref"><xsl:call-template name="div-label"/></h3>
      </xsl:if>
      <xsl:apply-templates/>
    </section>
  </xsl:template>

  <xsl:template match="head">
    <xsl:element name="h{min((2 + count(ancestor::div[not(@type = 'edition')]), 5))}">
      <xsl:attribute name="class" select="'tx-head'"/>
      <xsl:call-template name="lang-attr"/>
      <xsl:apply-templates/>
    </xsl:element>
  </xsl:template>

  <xsl:template match="p | ab">
    <p class="tx-p"><xsl:call-template name="lang-attr"/><xsl:apply-templates/></p>
  </xsl:template>

  <xsl:template match="trailer"><p class="tx-trailer"><xsl:apply-templates/></p></xsl:template>

  <xsl:template match="lg">
    <div class="tx-lg"><xsl:call-template name="lang-attr"/><xsl:apply-templates/></div>
  </xsl:template>

  <xsl:template match="l">
    <xsl:variable name="five" select="@n castable as xs:integer and xs:integer(@n) mod 5 = 0"/>
    <div class="tx-l{if (@n and not($five) and @n castable as xs:integer) then '' else if (@n) then ' tx-l--n' else ''}">
      <xsl:call-template name="lang-attr"/>
      <xsl:if test="@n"><span class="tx-l__n{if ($five) then ' tx-l__n--5' else ''}"><xsl:value-of select="@n"/></span></xsl:if>
      <span class="tx-l__t"><xsl:apply-templates/></span>
    </div>
  </xsl:template>

  <!-- drama -->
  <xsl:template match="sp">
    <div class="tx-sp">
      <div class="tx-sp__who"><xsl:apply-templates select="speaker" mode="who"/></div>
      <div class="tx-sp__what"><xsl:apply-templates select="node()[not(self::speaker)]"/></div>
    </div>
  </xsl:template>
  <xsl:template match="speaker" mode="who"><xsl:apply-templates/></xsl:template>
  <xsl:template match="speaker"><span class="tx-speaker"><xsl:apply-templates/></span></xsl:template>

  <xsl:template match="stage">
    <span class="tx-a tx-a--stage tx-stage" data-aside="{generate-id()}"><xsl:apply-templates/></span>
  </xsl:template>
  <xsl:template match="castList | castItem"><div class="tx-cast"><xsl:apply-templates/></div></xsl:template>

  <!-- ===================================================================== page and line breaks -->
  <xsl:template match="lb">
    <span class="tx-lb{if (@break = 'no') then ' tx-lb--cont' else ''}" data-n="{@n}"/>
  </xsl:template>
  <xsl:template match="pb | cb">
    <span class="tx-pb tx-pb--{local-name()}" title="{local-name()}{if (@ed) then concat(' (', @ed, ')') else ''}">
      <xsl:value-of select="if (self::cb) then 'col.' else 'p.'"/><xsl:text> </xsl:text><xsl:value-of select="@n"/>
      <xsl:if test="@ed"><sup><xsl:value-of select="@ed"/></sup></xsl:if>
    </span>
  </xsl:template>
  <xsl:template match="milestone">
    <xsl:if test="@n">
      <span class="tx-ms tx-ms--{(@unit, 'x')[1]}" title="{(@unit, 'milestone')[1]}{if (@ed) then concat(' (', @ed, ')') else ''}">
        <xsl:value-of select="if (@unit = ('chapter','section','card','verse','paragraph')) then '§' else ''"/><xsl:value-of select="@n"/>
      </span>
    </xsl:if>
  </xsl:template>

  <!-- ===================================================================== editorial interventions -->
  <xsl:template match="note">
    <a class="tx-a tx-a--note tx-nref" href="#s-{generate-id()}" data-aside="{generate-id()}"><xsl:number level="any" count="note" from="body"/></a>
  </xsl:template>

  <xsl:template match="corr | reg | expan | abbr | add | del | supplied | unclear | surplus">
    <span class="tx-a tx-a--{local-name()}" data-aside="{generate-id()}"><xsl:call-template name="lang-attr"/><xsl:if test="@reason"><xsl:attribute name="data-reason" select="@reason"/></xsl:if><xsl:if test="@place"><xsl:attribute name="data-place" select="@place"/></xsl:if><xsl:apply-templates/></span>
  </xsl:template>

  <xsl:template match="gap">
    <span class="tx-a tx-a--gap" data-aside="{generate-id()}" data-reason="{@reason}">
      <xsl:choose>
        <xsl:when test="@quantity castable as xs:integer and xs:integer(@quantity) le 12"><xsl:value-of select="string-join((1 to xs:integer(@quantity)) ! '·', '')"/></xsl:when>
        <xsl:otherwise>…</xsl:otherwise>
      </xsl:choose>
    </span>
  </xsl:template>

  <xsl:template match="choice"><xsl:apply-templates/></xsl:template>

  <!-- ===================================================================== phrase level -->
  <xsl:template match="hi">
    <span class="tx-hi tx-hi--{(@rend, 'x')[1]}"><xsl:apply-templates/></span>
  </xsl:template>
  <xsl:template match="foreign"><i class="tx-foreign"><xsl:call-template name="lang-attr"/><xsl:apply-templates/></i></xsl:template>
  <xsl:template match="quote"><q class="tx-quote"><xsl:call-template name="lang-attr"/><xsl:apply-templates/></q></xsl:template>
  <xsl:template match="title"><cite class="tx-title"><xsl:apply-templates/></cite></xsl:template>
  <xsl:template match="name"><span class="tx-name tx-name--{(@type, 'x')[1]}"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="num"><span class="tx-num"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="ref"><span class="tx-ref-inline"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="bibl | listWit | witness"><span class="tx-bibl"><xsl:apply-templates/></span></xsl:template>

  <xsl:template match="text()"><xsl:value-of select="."/></xsl:template>

  <xsl:template name="lang-attr">
    <xsl:if test="@xml:lang"><xsl:attribute name="lang" select="@xml:lang"/></xsl:if>
  </xsl:template>

  <!-- ===================================================================== side notes (one per annotation) -->
  <xsl:template name="aside-shell">
    <xsl:param name="kind" select="local-name()"/>
    <xsl:param name="label"/>
    <xsl:param name="body" as="node()*"/>
    <aside id="s-{generate-id()}" class="tx-aside tx-aside--{$kind}" data-for="{generate-id()}" data-kind="{$kind}">
      <div class="tx-aside__k"><xsl:value-of select="$label"/></div>
      <div class="tx-aside__b"><xsl:sequence select="$body"/></div>
    </aside>
  </xsl:template>

  <xsl:template match="note" mode="aside">
    <xsl:call-template name="aside-shell">
      <xsl:with-param name="label"><xsl:number level="any" count="note" from="body"/>. <xsl:value-of select="(@type[. != 'editorial'], 'Editorial note')[1]"/></xsl:with-param>
      <xsl:with-param name="body"><xsl:apply-templates select="node()"/></xsl:with-param>
    </xsl:call-template>
  </xsl:template>

  <xsl:template match="add" mode="aside">
    <xsl:call-template name="aside-shell">
      <xsl:with-param name="label" select="concat('Added', if (@place) then concat(' (', @place, ')') else '')"/>
      <xsl:with-param name="body"><xsl:apply-templates select="node()"/></xsl:with-param>
    </xsl:call-template>
  </xsl:template>
  <xsl:template match="del | surplus" mode="aside">
    <xsl:call-template name="aside-shell">
      <xsl:with-param name="kind" select="'del'"/>
      <xsl:with-param name="label" select="if (self::surplus) then 'Surplus in the source' else 'Deleted in the source'"/>
      <xsl:with-param name="body"><xsl:apply-templates select="node()"/></xsl:with-param>
    </xsl:call-template>
  </xsl:template>
  <xsl:template match="corr" mode="aside">
    <xsl:call-template name="aside-shell">
      <xsl:with-param name="label" select="'Corrected by the editor'"/>
      <xsl:with-param name="body"><span class="tx-aside__q"><xsl:apply-templates select="node()"/></span>
        <xsl:if test="@resp or @cert"><span class="tx-aside__m"><xsl:value-of select="string-join((@resp ! concat('by ', .), @cert ! concat('certainty: ', .)), ' · ')"/></span></xsl:if></xsl:with-param>
    </xsl:call-template>
  </xsl:template>
  <xsl:template match="reg" mode="aside">
    <xsl:call-template name="aside-shell">
      <xsl:with-param name="label" select="'Spelling regularised'"/>
      <xsl:with-param name="body"><span class="tx-aside__q"><xsl:apply-templates select="node()"/></span></xsl:with-param>
    </xsl:call-template>
  </xsl:template>
  <xsl:template match="expan | abbr" mode="aside">
    <xsl:call-template name="aside-shell">
      <xsl:with-param name="kind" select="'expan'"/>
      <xsl:with-param name="label" select="if (self::expan) then 'Abbreviation expanded' else 'Abbreviation'"/>
      <xsl:with-param name="body"><span class="tx-aside__q"><xsl:apply-templates select="node()"/></span></xsl:with-param>
    </xsl:call-template>
  </xsl:template>
  <xsl:template match="supplied" mode="aside">
    <xsl:call-template name="aside-shell">
      <xsl:with-param name="label" select="concat('Supplied by the editor', if (@reason) then concat(' (', @reason, ')') else '')"/>
      <xsl:with-param name="body"><span class="tx-aside__q"><xsl:apply-templates select="node()"/></span></xsl:with-param>
    </xsl:call-template>
  </xsl:template>
  <xsl:template match="gap" mode="aside">
    <xsl:call-template name="aside-shell">
      <xsl:with-param name="label" select="concat('Gap', if (@reason) then concat(' (', @reason, ')') else '')"/>
      <xsl:with-param name="body"><xsl:value-of select="string-join((@quantity ! concat(., ' ', (current()/@unit, 'units')[1]), @extent), ' · ')"/></xsl:with-param>
    </xsl:call-template>
  </xsl:template>
  <xsl:template match="unclear" mode="aside">
    <xsl:call-template name="aside-shell">
      <xsl:with-param name="label" select="concat('Unclear reading', if (@reason) then concat(' (', @reason, ')') else '')"/>
      <xsl:with-param name="body"><span class="tx-aside__q"><xsl:apply-templates select="node()"/></span></xsl:with-param>
    </xsl:call-template>
  </xsl:template>
  <xsl:template match="stage" mode="aside">
    <xsl:call-template name="aside-shell">
      <xsl:with-param name="label" select="concat('Stage direction', if (@type) then concat(' (', @type, ')') else '')"/>
      <xsl:with-param name="body"><xsl:apply-templates select="node()"/></xsl:with-param>
    </xsl:call-template>
  </xsl:template>
</xsl:stylesheet>
