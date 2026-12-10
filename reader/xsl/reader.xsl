<?xml version="1.0" encoding="UTF-8"?>
<!--
  Reading view of a text adapted to the Biblissima profile: the TEXT only.

  Input : TEI conforming to out/biblissima.rng (so only the 76 allowed elements ever occur).
  Output: one HTML fragment <div class="tx-doc"> made of
            .tx-text  (the text itself, with its Leiden marks)
            .tx-rail  (the entries of the notes: <section class="bt-entries" data-kind="note|app"> of <aside class="bt-entry">)

  Notes: a note is <a class="bt-ref" data-kind="note" id="r-ID" href="#e-ID">1</a> in the text and
  <aside class="bt-entry" id="e-ID" data-ref="r-ID" data-n data-type> in its entries. A critical apparatus note is carried by its
  lemma, <span class="bt-ref" data-kind="app" id="r-ID" data-entry="e-ID">lemma</span>, and its entry reads bt-lem / bt-rdg / bt-wit.
  No metadata, counts of annotations or outline: see reader-panels.xsl, which imports this stylesheet and adds them.
  Because the profile keeps one reading per duet (sic/corr, orig/reg, abbr/expan), the text says what was done to it
  (Expansion, Correction, Normalisation, in the tooltip) but not what the source had.
-->
<xsl:stylesheet xmlns:bt="https://biblissima.fr/ns/reader" version="3.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:tei="http://www.tei-c.org/ns/1.0"
  xpath-default-namespace="http://www.tei-c.org/ns/1.0"
  exclude-result-prefixes="xs tei bt">

  <xsl:output method="html" html-version="5" indent="no" encoding="UTF-8"/>
  <xsl:strip-space elements="TEI text body div lg sp castList"/>

  <!-- 'manuscript' shows line breaks as lines by default -->
  <xsl:param name="genre" select="'prose'"/>

  <xsl:key name="by-id" match="*" use="generate-id()"/>

  <!-- ===================================================================== document
       The output is the text and its entries, nothing else: no metadata, no counts, no outline (those are in reader-panels.xsl). -->
  <xsl:template match="/TEI">
    <div class="tx-doc" data-genre="{$genre}" data-lang="{(text/@xml:lang, //profileDesc//language/@ident, 'und')[1]}">
      <xsl:call-template name="text-block"/>
      <xsl:call-template name="rail-block"/>
    </div>
  </xsl:template>

  <xsl:template name="text-block">
    <div class="tx-text" lang="{(text/@xml:lang, 'und')[1]}">
      <xsl:apply-templates select="text/body"/>
    </div>
  </xsl:template>

  <xsl:template name="rail-block">
    <div class="tx-rail" aria-label="Notes">
      <!-- what sits inside a note is shown inside that note, not as an entry of its own -->
      <xsl:if test="text//note[not(ancestor::note)][not(@type = 'apparatus')]">
        <section class="bt-entries" data-kind="note">
          <xsl:apply-templates select="text//note[not(ancestor::note)][not(@type = 'apparatus')]" mode="aside"/>
        </section>
      </xsl:if>
      <xsl:if test="text//note[not(ancestor::note)][@type = 'apparatus']">
        <section class="bt-entries" data-kind="app">
          <xsl:apply-templates select="text//note[not(ancestor::note)][@type = 'apparatus']" mode="aside"/>
        </section>
      </xsl:if>
    </div>
  </xsl:template>

  <xsl:template name="div-label">
    <xsl:choose>
      <xsl:when test="head[1][normalize-space(.)]"><xsl:value-of select="normalize-space(string-join(head[1]//text()[not(ancestor::note)], ''))"/></xsl:when>
      <xsl:otherwise>
        <xsl:value-of select="string-join((@subtype, @type, @n)[. != '' and not(. = ('textpart', 'edition'))][1 to 1], '')"/>
        <xsl:if test="@n[not(. = ('text', 'body', 'main'))]"><xsl:text> </xsl:text><xsl:value-of select="@n"/></xsl:if>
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
      <xsl:if test="not(head) and (@n[not(. = ('text', 'body', 'main'))] or @subtype) and not(@subtype = ('edition'))">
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
    <div class="tx-l{if (@n and not($five) and @n castable as xs:integer) then '' else if (@n) then ' tx-l--n' else ''}{if (@n) then '' else ' tx-l--nonum'}">
      <xsl:call-template name="lang-attr"/>
      <span class="tx-l__n{if ($five) then ' tx-l__n--5' else ''}"><xsl:value-of select="@n"/></span>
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
    <span class="tx-a tx-a--stage tx-stage" title="stage direction"><xsl:apply-templates/></span>
  </xsl:template>
  <xsl:template match="castList | castItem"><div class="tx-cast"><xsl:apply-templates/></div></xsl:template>

  <!-- ===================================================================== page and line breaks -->
  <xsl:template match="lb">
    <span class="tx-lb{if (@break = 'no') then ' tx-lb--cont' else ''}" data-n="{@n}"/>
  </xsl:template>
  <xsl:template match="pb[not(@n)] | cb[not(@n)]"/>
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
  <!-- note anchor: <a class="bt-ref" data-kind="note" id="r-ID" href="#e-ID">1</a>   entry: <aside class="bt-entry" id="e-ID" data-ref="r-ID"> -->
  <xsl:template match="note[not(@type = 'apparatus')]">
    <a class="bt-ref" data-kind="note" id="r-{generate-id()}" href="#e-{generate-id()}"><xsl:number level="any" count="note[not(@type = 'apparatus')]" from="body"/></a>
  </xsl:template>

  <!-- variants: the lemma in the text is the anchor, <span class="bt-ref" data-kind="app" id="r-ID" data-entry="e-ID">lemma</span>.
       The note itself leaves nothing in the text, except when it has no lemma to hold it (an addition): an empty anchor. -->
  <xsl:key name="app-note" match="note[@type = 'apparatus'][@target]" use="substring(@target, 2)"/>
  <xsl:template match="note[@type = 'apparatus']">
    <xsl:if test="not(@target)"><xsl:call-template name="app-ref"/></xsl:if>
  </xsl:template>
  <!-- letter of a variant: a, b, c ... z, aa, ab ... running on through the whole text, the same rank as data-n -->
  <xsl:template name="app-letter">
    <xsl:param name="note" select="."/>
    <xsl:variable name="rank" select="count($note/preceding::note[@type = 'apparatus']) + 1"/>
    <xsl:value-of select="if ($rank le 26) then codepoints-to-string(96 + $rank) else concat(codepoints-to-string(96 + ($rank - 1) idiv 26), codepoints-to-string(97 + ($rank - 1) mod 26))"/>
  </xsl:template>
  <xsl:template name="app-ref">
    <xsl:param name="note" select="."/>
    <xsl:param name="content" as="node()*"/>
    <span class="bt-ref" data-kind="app" id="r-{generate-id($note)}" data-entry="e-{generate-id($note)}">
      <xsl:attribute name="data-n" select="count($note/preceding::note[@type = 'apparatus']) + 1"/>
      <xsl:attribute name="data-l"><xsl:call-template name="app-letter"><xsl:with-param name="note" select="$note"/></xsl:call-template></xsl:attribute>
      <xsl:sequence select="$content"/>
    </span>
  </xsl:template>
  <xsl:template match="seg[@type = 'lemma']">
    <xsl:variable name="n" select="key('app-note', string(@xml:id))[1]"/>
    <xsl:choose>
      <xsl:when test="$n"><xsl:call-template name="app-ref"><xsl:with-param name="note" select="$n"/><xsl:with-param name="content"><xsl:apply-templates/></xsl:with-param></xsl:call-template></xsl:when>
      <xsl:otherwise><xsl:apply-templates/></xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- Leiden conventions, drawn by the stylesheet: [lost]  ⟨omitted⟩  {surplus}  ⟦erased⟧  \added/  (expanded)  dotted letters = unclear -->
  <xsl:template match="corr | reg | expan | abbr | add | del | supplied | unclear | surplus">
    <span class="tx-a tx-a--{local-name()}" title="{(map{'expan': 'Expansion', 'abbr': 'Abbreviation', 'corr': 'Correction', 'reg': 'Normalisation', 'add': 'Addition', 'del': 'Deletion', 'supplied': 'Supplied text', 'unclear': 'Unclear reading', 'surplus': 'Surplus text'})(local-name())}{(@reason, @place)[1] ! concat(' (', ., ')')}">
      <xsl:call-template name="lang-attr"/>
      <xsl:if test="@reason"><xsl:attribute name="data-reason" select="@reason"/></xsl:if>
      <xsl:if test="@place"><xsl:attribute name="data-place" select="@place"/></xsl:if>
      <xsl:apply-templates/>
    </span>
  </xsl:template>
  <!-- unclear letters carry a dot below -->
  <xsl:template match="unclear//text()"><xsl:value-of select="replace(., '(\p{L})', '$1&#x323;')"/></xsl:template>

  <xsl:template match="gap">
    <xsl:variable name="q" select="if (@quantity castable as xs:integer) then xs:integer(@quantity) else ()"/>
    <span class="tx-a tx-a--gap" title="gap{@reason ! concat(' (', ., ')')}" data-reason="{@reason}">
      <xsl:choose>
        <xsl:when test="@reason = 'illegible' and (empty($q) or $q le 3)"><xsl:value-of select="string-join((1 to (($q, 1)[1])) ! '.', '')"/></xsl:when>
        <xsl:when test="exists($q) and $q le 12"><xsl:value-of select="concat('[.', $q, ']')"/></xsl:when>
        <xsl:otherwise>[---]</xsl:otherwise>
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
  <xsl:template match="name"><span class="tx-name"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="num"><span class="tx-num"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="ref"><span class="tx-ref-inline"><xsl:apply-templates/></span></xsl:template>
  <xsl:template match="bibl | listWit | witness"><span class="tx-bibl"><xsl:apply-templates/></span></xsl:template>

  <xsl:template match="text()"><xsl:value-of select="."/></xsl:template>

  <xsl:template name="lang-attr">
    <xsl:if test="@xml:lang"><xsl:attribute name="lang" select="@xml:lang"/></xsl:if>
  </xsl:template>

  <!-- ===================================================================== side notes (one per annotation) -->
  <!-- sigla declared in the header (editorialDecl: "Variants: C1 = ... ; C2 = ...") -->
  <xsl:variable name="sigla" select="for $d in tokenize(substring-after(string-join(/TEI/teiHeader/encodingDesc/editorialDecl/p[starts-with(normalize-space(.), 'Variants:')], ' '), 'Variants:'), ' ; ') return normalize-space(substring-before($d, ' = '))"/>

  <!-- citable reference of the place of a note: the numbers of the divisions that carry one, then the verse line (as in the citation structure) -->
  <xsl:function name="bt:loc" as="xs:string">
    <xsl:param name="n" as="element()"/>
    <xsl:sequence select="string-join(($n/ancestor::div[not(@type = 'edition')]/@n[. != ''], $n/ancestor::l[1]/@n[. != '']), '.')"/>
  </xsl:function>

  <!-- <aside class="bt-entry" id="e-ID" data-ref="r-ID" data-n="1" data-type="..."><span class="bt-entry__n">1</span> content (markup kept)</aside> -->
  <xsl:template match="note[not(@type = 'apparatus')]" mode="aside">
    <aside class="bt-entry" id="e-{generate-id()}" data-ref="r-{generate-id()}" data-type="{@type}">
      <xsl:attribute name="data-n"><xsl:number level="any" count="note[not(@type = 'apparatus')]" from="body"/></xsl:attribute>
      <span class="bt-entry__n"><xsl:number level="any" count="note[not(@type = 'apparatus')]" from="body"/></span>
      <xsl:text> </xsl:text>
      <xsl:apply-templates select="node()"/>
    </aside>
  </xsl:template>

  <!-- an apparatus note reads "lemma sigla] reading sigla ; reading sigla":
       <aside class="bt-entry" ...><span class="bt-lem">lemma <span class="bt-wit">A</span></span> <span class="bt-rdg">reading <span class="bt-wit">B C</span></span></aside> -->
  <xsl:template match="note[@type = 'apparatus']" mode="aside">
    <xsl:variable name="txt" select="normalize-space(.)"/>
    <xsl:variable name="lw" select="tokenize(normalize-space(substring-before($txt, ']')), '\s+')"/>
    <xsl:variable name="lns" select="count($lw[. = $sigla])"/>
    <xsl:variable name="ltrail" select="if ($lns gt 0 and (every $x in subsequence($lw, count($lw) - $lns + 1) satisfies $x = $sigla)) then $lns else 0"/>
    <aside class="bt-entry" id="e-{generate-id()}" data-ref="r-{generate-id()}" data-n="{count(preceding::note[@type = 'apparatus']) + 1}">
      <xsl:attribute name="data-l"><xsl:call-template name="app-letter"/></xsl:attribute>
      <xsl:if test="bt:loc(.) != ''"><xsl:attribute name="data-loc" select="bt:loc(.)"/></xsl:if>
      <span class="bt-lem">
        <xsl:value-of select="string-join(subsequence($lw, 1, count($lw) - $ltrail), ' ')"/>
        <xsl:if test="$ltrail gt 0"><xsl:text> </xsl:text><span class="bt-wit"><xsl:value-of select="string-join(subsequence($lw, count($lw) - $ltrail + 1), ' ')"/></span></xsl:if>
      </span>
      <xsl:for-each select="tokenize(substring-after($txt, ']'), '\s;\s')">
        <xsl:variable name="w" select="tokenize(normalize-space(.), '\s+')"/>
        <xsl:variable name="ns" select="count($w[. = $sigla])"/>
        <xsl:variable name="trail" select="if ($ns gt 0 and (every $x in subsequence($w, count($w) - $ns + 1) satisfies $x = $sigla)) then $ns else 0"/>
        <xsl:text> </xsl:text>
        <span class="bt-rdg">
          <xsl:value-of select="string-join(subsequence($w, 1, count($w) - $trail), ' ')"/>
          <xsl:if test="$trail gt 0"><xsl:text> </xsl:text><span class="bt-wit"><xsl:value-of select="string-join(subsequence($w, count($w) - $trail + 1), ' ')"/></span></xsl:if>
        </span>
      </xsl:for-each>
    </aside>
  </xsl:template>

</xsl:stylesheet>
