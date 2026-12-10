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
  <xsl:param name="toc-max" select="600" as="xs:integer"/>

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
