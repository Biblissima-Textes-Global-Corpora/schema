<?xml version="1.0" encoding="UTF-8"?>
<!--
  Normalise any corpus TEI to the Biblissima profile (default preset).
  Per-corpus adapters in ../adapters import this file and override templates or parameters.

  Principles
  - Anything the profile does not allow is unwrapped (its text is kept) and reported with xsl:message.
  - Apparatus is reduced to the main reading (lem); see choice editorial.app (deferred).
  - Vocabularies are mapped through the tables below; what cannot be mapped is dropped, not guessed.
  - Nothing is invented for required header fields: a missing licence stays missing and fails validation.
  - Repositories without citeStructure are *assumed* to have one: a default is added (param cite-default).
-->
<xsl:stylesheet version="3.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:map="http://www.w3.org/2005/xpath-functions/map"
  xmlns:bib="https://biblissima.fr/ns/profile"
  xmlns:tei="http://www.tei-c.org/ns/1.0"
  xmlns="http://www.tei-c.org/ns/1.0"
  exclude-result-prefixes="xs map bib tei">

  <xsl:include href="allowed-elements.xsl"/>
  <xsl:output method="xml" indent="no" encoding="UTF-8"/>
  <xsl:mode on-no-match="shallow-copy"/>

  <xsl:param name="cite-default" as="xs:boolean" select="true()"/>
  <xsl:param name="quiet" as="xs:boolean" select="true()"/>
  <!-- Set by an adapter ONLY when the repository states it (README / LICENSE). Never defaulted. -->
  <xsl:param name="licence-target" as="xs:string" select="''"/>
  <xsl:param name="licence-label" as="xs:string" select="''"/>
  <!-- Language of the whole repository when files declare none (adapter-level fact, not a guess per file). -->
  <xsl:param name="default-lang" as="xs:string" select="''"/>
  <xsl:param name="publisher-default" as="xs:string" select="''"/>

  <!-- ================================================================ vocabularies -->
  <xsl:variable name="lang-map" as="map(xs:string, xs:string)" select="map{
    'lat':'la','lt':'la','lalt':'la','eng':'en','fra':'fr','fre':'fr','deu':'de','ger':'de',
    'greek':'grc','grk':'grc','gre':'grc','xgrc':'grc','heb':'he','gre-x':'grc','la-Grek':'grc','grc-Latn':'grc',
    'spa':'es','ita':'it','cat':'ca','por':'pt'}"/>
  <xsl:variable name="rend-map" as="map(xs:string, xs:string)" select="map{
    'italic':'italic','italics':'italic','ital':'italic','i':'italic',
    'bold':'bold','gras':'bold','b':'bold',
    'superscript':'superscript','sup':'superscript','super':'superscript','exp':'superscript',
    'subscript':'subscript','sub':'subscript','underline':'underline','souligne':'underline',
    'smallcaps':'smallcaps','sc':'smallcaps','pmaj':'smallcaps','uppercase':'uppercase',
    'overline':'overline','spaced':'spaced','espacement':'spaced','letter-spacing':'spaced','expanded':'spaced',
    'rubricated':'rubricated','rubrique':'rubricated','c-red':'rubricated','color-red':'rubricated',
    'initial':'initial','initiale':'initial','lettrine':'initial','decorated-initial':'initial',
    'large':'large','very-large':'large','small':'small','line-through':'strikethrough','strikethrough':'strikethrough'}"/>
  <xsl:variable name="unit-map" as="map(xs:string, xs:string)" select="map{
    'para':'paragraph','paragraph':'paragraph','section':'section','subsection':'subsection','chapter':'chapter',
    'page':'page','ed1page':'page','ed2page':'page','altpage1':'page','pageseg':'page','column':'column','folio':'folio',
    'line':'line','teubner-line':'line','bekker-line':'line','verse':'verse','letter':'letter','quire':'quire',
    'kephalaion':'kephalaion','segmentation':'segmentation'}"/>
  <xsl:variable name="note-map" as="map(xs:string, xs:string)" select="map{
    'footnote':'footnote','foodnote':'footnote','footnote1':'footnote','marginal':'marginal','margin':'marginal','margial':'marginal',
    'editorial':'editorial','witness':'witness','witnesses':'witness','reference':'reference','philologique':'philological',
    'philological':'philological','person':'person','place':'place'}"/>
  <xsl:variable name="reasons" select="tokenize('omitted lost illegible lacuna undefined')"/>
  <xsl:variable name="places" select="tokenize('above below margin inline overstrike')"/>
  <xsl:variable name="seg-types" select="tokenize('lemma enumerator speaker number paragraph head other')"/>

  <xsl:function name="bib:lang" as="xs:string">
    <xsl:param name="l" as="xs:string?"/>
    <xsl:sequence select="(map:get($lang-map, normalize-space($l)), normalize-space($l))[1]"/>
  </xsl:function>
  <xsl:function name="bib:tokens" as="xs:string*">
    <xsl:param name="s" as="xs:string?"/>
    <xsl:sequence select="tokenize(lower-case(normalize-space($s)), '[\s;,]+')[. != '']"/>
  </xsl:function>
  <xsl:function name="bib:norm" as="xs:string">
    <xsl:param name="n" as="node()*"/>
    <xsl:sequence select="normalize-space(string-join($n, ' '))"/>
  </xsl:function>
  <xsl:template name="warn">
    <xsl:param name="m"/>
    <xsl:if test="not($quiet)"><xsl:message select="concat('[normalize] ', $m)"/></xsl:if>
  </xsl:template>

  <!-- ================================================================ attributes -->
  <xsl:template match="@*[namespace-uri() != '' and namespace-uri() != 'http://www.w3.org/XML/1998/namespace']"/>
  <!-- closed attribute lists: anything the profile does not declare on this element is dropped (generated list) -->
  <xsl:template match="@*[not(concat(local-name(..), '@', name()) = $allowed-attributes)]" priority="10"/>
  <xsl:template match="@xml:base | @id | @style | @default | @TEIform | @doctype | @full | @sample | @org | @part | @resp | @ana | @rendition | @facs[. = '']"/>
  <xsl:template match="@xml:lang | @ident[parent::tei:language]">
    <xsl:attribute name="{name()}" select="bib:lang(.)"/>
  </xsl:template>
  <xsl:template match="@n[starts-with(., 'urn:cts:')]"/>

  <!-- ================================================================ unknown elements -->
  <xsl:template match="*[not(namespace-uri() = 'http://www.tei-c.org/ns/1.0' and local-name() = $allowed-elements)]" priority="-0.5">
    <xsl:call-template name="warn"><xsl:with-param name="m" select="concat('unwrapped &lt;', name(), '&gt;')"/></xsl:call-template>
    <xsl:apply-templates select="node()"/>
  </xsl:template>
  <xsl:template match="tei:pc | tei:w | tei:g | tei:am | tei:caesura | tei:origDate"><xsl:apply-templates select="node()"/></xsl:template>
  <!-- ex = letters supplied by an expansion. Alone it becomes expan; inside abbr/expan it is just text. -->
  <xsl:template match="tei:ex[not(ancestor::tei:expan or ancestor::tei:abbr)]"><expan><xsl:apply-templates select="node()"/></expan></xsl:template>
  <xsl:template match="tei:ex"><xsl:apply-templates select="node()"/></xsl:template>
  <xsl:template match="processing-instruction() | comment()"/>
  <xsl:template match="tei:said"><quote type="direct"><xsl:apply-templates select="@xml:lang | node()"/></quote></xsl:template>

  <!-- ================================================================ apparatus: main reading only -->
  <xsl:template match="tei:app"><xsl:apply-templates select="tei:lem/node()"/></xsl:template>
  <xsl:template match="tei:rdg | tei:rdgGrp | tei:witDetail"/>

  <!-- ================================================================ choice -->
  <xsl:template match="tei:choice">
    <!-- context rules (generated): inside choice, a forbidden reading is dropped when its "when" reading is present -->
    <xsl:variable name="kids" select="*"/>
    <xsl:variable name="kept" select="$kids[not(some $x in $context-exclusions satisfies
        (tokenize($x, '\|')[1] = 'choice' and tokenize($x, '\|')[3] = local-name(.)
         and exists($kids[local-name() = tokenize($x, '\|')[2]])))]"/>
    <xsl:choose>
      <xsl:when test="count($kept) ge 2">
        <choice><xsl:apply-templates select="@xml:lang"/><xsl:apply-templates select="$kept"/></choice>
      </xsl:when>
      <xsl:when test="count($kept) = 1">
        <xsl:apply-templates select="$kept"/>
      </xsl:when>
    </xsl:choose>
  </xsl:template>
  <xsl:template match="tei:sic[not(parent::tei:choice)]"><xsl:apply-templates select="node()"/></xsl:template>
  <xsl:template match="tei:expan[not(parent::tei:choice)]/@*[not(name() = 'xml:lang')]"/>
  <xsl:template match="tei:orig | tei:reg | tei:abbr | tei:expan | tei:sic | tei:corr">
    <xsl:copy><xsl:apply-templates select="@xml:lang | node()"/></xsl:copy>
  </xsl:template>

  <!-- ================================================================ closed vocabularies -->
  <xsl:template match="tei:hi">
    <xsl:variable name="r" select="distinct-values(for $t in bib:tokens(@rend) return map:get($rend-map, $t))"/>
    <xsl:choose>
      <xsl:when test="exists($r)"><hi rend="{string-join($r, ' ')}"><xsl:apply-templates select="@xml:lang | node()"/></hi></xsl:when>
      <xsl:otherwise><xsl:apply-templates select="node()"/></xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <xsl:template match="tei:milestone">
    <milestone unit="{(map:get($unit-map, lower-case(normalize-space(@unit))), 'other')[1]}">
      <xsl:apply-templates select="@n | @ed"/>
    </milestone>
  </xsl:template>
  <xsl:template match="tei:note">
    <xsl:variable name="t" select="map:get($note-map, lower-case(normalize-space(@type)))"/>
    <note type="{($t, 'editorial')[1]}">
      <xsl:variable name="p" select="lower-case(normalize-space(@place))"/>
      <xsl:if test="$p = ('inline','margin','foot','end','above','below')"><xsl:attribute name="place" select="$p"/></xsl:if>
      <xsl:apply-templates select="@n | @xml:lang | @target | node()"/>
    </note>
  </xsl:template>
  <xsl:template match="tei:gap | tei:supplied">
    <xsl:variable name="r" select="lower-case(normalize-space(@reason))"/>
    <xsl:element name="{local-name()}" namespace="http://www.tei-c.org/ns/1.0">
      <xsl:attribute name="reason" select="if ($r = $reasons) then $r else 'undefined'"/>
      <xsl:if test="self::tei:gap and @unit = ('chars','lines','words')"><xsl:copy-of select="@unit, @quantity"/></xsl:if>
      <xsl:apply-templates select="@xml:lang | @n | node()"/>
    </xsl:element>
  </xsl:template>
  <xsl:template match="tei:unclear">
    <unclear>
      <xsl:if test="normalize-space(@reason) = ('damage','illegible','ink','other')"><xsl:copy-of select="@reason"/></xsl:if>
      <xsl:apply-templates select="node()"/>
    </unclear>
  </xsl:template>
  <xsl:template match="tei:add">
    <add>
      <xsl:if test="normalize-space(@place) = $places"><xsl:attribute name="place" select="normalize-space(@place)"/></xsl:if>
      <xsl:apply-templates select="node()"/>
    </add>
  </xsl:template>
  <xsl:template match="tei:seg">
    <xsl:choose>
      <xsl:when test="@type = $seg-types"><seg type="{@type}"><xsl:apply-templates select="@xml:lang | @n | node()"/></seg></xsl:when>
      <xsl:when test="@xml:lang"><foreign xml:lang="{bib:lang(@xml:lang)}"><xsl:apply-templates select="node()"/></foreign></xsl:when>
      <xsl:otherwise><xsl:apply-templates select="node()"/></xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <xsl:template match="tei:foreign">
    <foreign xml:lang="{bib:lang((@xml:lang, 'und')[1])}"><xsl:apply-templates select="node()"/></foreign>
  </xsl:template>
  <xsl:template match="tei:quote">
    <quote>
      <xsl:if test="normalize-space(@type) = ('direct','lemma','poetry','prose','blockquote')"><xsl:copy-of select="@type"/></xsl:if>
      <xsl:apply-templates select="@xml:lang | node()"/>
    </quote>
  </xsl:template>
  <xsl:template match="tei:lg">
    <lg>
      <xsl:if test="normalize-space(@type) = ('stanza','couplet','tercet','quatrain','sonnet','strophe','refrain','other')"><xsl:copy-of select="@type"/></xsl:if>
      <xsl:apply-templates select="@n | @xml:lang | node()"/>
    </lg>
  </xsl:template>
  <xsl:template match="tei:ref">
    <ref>
      <xsl:copy-of select="@target"/>
      <xsl:if test="normalize-space(@type) = ('locator','bibliographic','link')"><xsl:copy-of select="@type"/></xsl:if>
      <xsl:apply-templates select="@xml:lang | node()"/>
    </ref>
  </xsl:template>
  <xsl:template match="tei:ab">
    <ab>
      <xsl:if test="normalize-space(@type) = ('rubric','lacuna','incipit','explicit','title','other')"><xsl:copy-of select="@type"/></xsl:if>
      <xsl:apply-templates select="@n | @xml:lang | node()"/>
    </ab>
  </xsl:template>
  <xsl:template match="tei:pb | tei:cb | tei:lb">
    <xsl:copy>
      <xsl:copy-of select="@n | @ed | @facs | @xml:id"/>
      <xsl:if test="@break = 'no'"><xsl:copy-of select="@break"/></xsl:if>
    </xsl:copy>
  </xsl:template>
  <xsl:template match="tei:lb[@type = ('paragraph','para')]"/>
  <xsl:template match="tei:space"/>
  <xsl:template match="tei:sp"><sp><xsl:copy-of select="@who"/><xsl:apply-templates select="@xml:lang | node()"/></sp></xsl:template>
  <xsl:template match="tei:name">
    <name>
      <xsl:copy-of select="@ref"/>
      <xsl:attribute name="type" select="(@type[normalize-space(.) = ('person','place','org','other')], 'other')[1]"/>
      <xsl:apply-templates select="node()"/>
    </name>
  </xsl:template>
  <!-- persName, placeName, orgName do not exist in the profile: they become name with a type -->
  <xsl:template match="tei:persName | tei:placeName | tei:orgName">
    <name type="{if (self::tei:persName) then 'person' else if (self::tei:placeName) then 'place' else 'org'}"><xsl:copy-of select="@ref | @xml:id"/><xsl:apply-templates select="node()"/></name>
  </xsl:template>

  <!-- ================================================================ divisions -->
  <xsl:template match="tei:div">
    <!-- @type and @subtype are free text; only their spelling is tidied (lower case, no spaces) -->
    <xsl:variable name="t" select="replace(lower-case(normalize-space(@type)), '\s+', '-')"/>
    <xsl:variable name="st" select="replace(lower-case(normalize-space(@subtype)), '\s+', '-')"/>
    <div>
      <xsl:attribute name="type" select="if ($t != '') then $t else 'textpart'"/>
      <xsl:if test="$st != ''"><xsl:attribute name="subtype" select="$st"/></xsl:if>
      <xsl:apply-templates select="@n[not(starts-with(., 'urn:'))] | @xml:lang"/>
      <xsl:call-template name="wrap-loose"><xsl:with-param name="nodes" select="node()"/></xsl:call-template>
    </div>
  </xsl:template>

  <!-- A div cannot hold bare text: runs of text and inline elements are wrapped in ab. -->
  <xsl:variable name="blocks" select="tokenize('div head p ab lg l sp stage note castList bibl list table trailer')"/>
  <xsl:template name="wrap-loose">
    <xsl:param name="nodes" as="node()*"/>
    <xsl:for-each-group select="$nodes" group-adjacent="not(self::tei:*[local-name() = $blocks])">
      <xsl:choose>
        <xsl:when test="current-grouping-key() and (current-group()[self::text()[normalize-space()] or self::tei:*[not(local-name() = ('pb','cb','lb','milestone'))]])">
          <xsl:element name="{if (current-group()[1]/preceding-sibling::tei:div) then 'trailer' else 'ab'}" namespace="http://www.tei-c.org/ns/1.0">
            <xsl:apply-templates select="current-group()"/>
          </xsl:element>
        </xsl:when>
        <xsl:otherwise><xsl:apply-templates select="current-group()"/></xsl:otherwise>
      </xsl:choose>
    </xsl:for-each-group>
  </xsl:template>

  <!-- body: its divisions are kept as they are -->
  <xsl:template match="tei:body">
    <body><xsl:call-template name="wrap-loose"><xsl:with-param name="nodes" select="node()"/></xsl:call-template></body>
  </xsl:template>

  <!-- ================================================================ header -->
  <xsl:function name="bib:resp-key" as="xs:string">
    <xsl:param name="t" as="xs:string"/>
    <xsl:variable name="s" select="lower-case($t)"/>
    <xsl:sequence select="
      if (matches($s, 'fund|financ|sponsor')) then 'funding'
      else if (matches($s, 'encod|codage|balis|markup|tei')) then 'encoding'
      else if (matches($s, 'transcr|saisie|keying')) then 'transcription'
      else if (matches($s, 'correct|relecture|proofread|revis')) then 'correction'
      else if (matches($s, 'convert|conversion')) then 'conversion'
      else if (matches($s, 'supervis|direct|princip|coordin')) then 'supervision'
      else if (matches($s, 'transl|traduc')) then 'translation'
      else 'edition'"/>
  </xsl:function>

  <xsl:template match="tei:teiHeader">
    <xsl:variable name="fd" select="tei:fileDesc"/>
    <teiHeader>
      <fileDesc>
        <titleStmt>
          <title><xsl:value-of select="bib:norm(($fd/tei:titleStmt/tei:title)[1])"/></title>
          <author><xsl:value-of select="bib:norm(($fd/tei:titleStmt/tei:author)[1])"/></author>
          <xsl:for-each select="$fd/tei:titleStmt/tei:editor[normalize-space()][position() le 3]">
            <editor><xsl:value-of select="bib:norm(.)"/></editor>
          </xsl:for-each>
          <xsl:for-each select="$fd/tei:titleStmt/tei:respStmt[tei:resp and (tei:persName or tei:name or tei:orgName)]">
            <respStmt>
              <resp key="{bib:resp-key(string((tei:resp)[1]))}"><xsl:value-of select="bib:norm((tei:resp)[1])"/></resp>
              <xsl:choose>
                <xsl:when test="tei:orgName"><name type="org"><xsl:value-of select="bib:norm((tei:orgName)[1])"/></name></xsl:when>
                <xsl:otherwise><name type="person"><xsl:value-of select="bib:norm((tei:persName | tei:name)[1])"/></name></xsl:otherwise>
              </xsl:choose>
            </respStmt>
          </xsl:for-each>
          <xsl:if test="not($fd/tei:titleStmt/tei:respStmt[tei:resp and (tei:persName or tei:name or tei:orgName)]) and $fd/tei:titleStmt/tei:editor[normalize-space()]">
            <!-- no usable respStmt: the editor is credited as responsible for the edition -->
            <respStmt><resp key="edition">Edited by</resp><name type="person"><xsl:value-of select="bib:norm(($fd/tei:titleStmt/tei:editor)[1])"/></name></respStmt>
          </xsl:if>
        </titleStmt>
        <publicationStmt>
          <publisher><xsl:value-of select="bib:norm(($fd/tei:publicationStmt/tei:publisher, $fd/tei:publicationStmt/tei:authority, $publisher-default[. != ''])[1])"/></publisher>
          <xsl:for-each select="$fd/tei:publicationStmt/tei:idno[not(starts-with(normalize-space(.), 'urn:cts')) and normalize-space()][1]">
            <idno type="{if (@type = ('shelfmark','urn','isbn','doi','filename')) then @type else 'other'}"><xsl:value-of select="normalize-space(.)"/></idno>
          </xsl:for-each>
          <xsl:variable name="lic" select="($fd/tei:publicationStmt//tei:licence[@target or .//@target])[1]"/>
          <xsl:variable name="ref" select="($fd/tei:publicationStmt/tei:availability//tei:ref[@target])[1]"/>
          <xsl:choose>
            <xsl:when test="$lic">
              <availability><licence target="{($lic/@target, $lic//@target)[1]}"><xsl:value-of select="bib:norm($lic/text()[normalize-space()])"/></licence></availability>
            </xsl:when>
            <xsl:when test="$ref">
              <availability><licence target="{$ref/@target}"><xsl:value-of select="bib:norm(($ref/text()[normalize-space()], $ref/@target)[1])"/></licence></availability>
            </xsl:when>
            <xsl:when test="$licence-target != ''">
              <availability><licence target="{$licence-target}"><xsl:value-of select="$licence-label"/></licence></availability>
            </xsl:when>
          </xsl:choose>
        </publicationStmt>
        <sourceDesc><xsl:call-template name="source-desc"><xsl:with-param name="sd" select="$fd/tei:sourceDesc"/></xsl:call-template></sourceDesc>
      </fileDesc>
      <encodingDesc>
        <xsl:variable name="cs" select="tei:encodingDesc/tei:refsDecl[tei:citeStructure][1]"/>
        <xsl:choose>
          <xsl:when test="$cs"><refsDecl><xsl:apply-templates select="$cs/tei:citeStructure" mode="cite"/></refsDecl></xsl:when>
          <xsl:when test="$cite-default">
            <!-- repository without citeStructure: assumed to have one (see header comment) -->
            <refsDecl><citeStructure unit="textpart" match="/TEI/text/body/div/div" use="@n"/></refsDecl>
          </xsl:when>
        </xsl:choose>
      </encodingDesc>
      <profileDesc>
        <langUsage>
          <!-- languages declared in the header, else those of the edition div(s) -->
          <xsl:for-each select="distinct-values(for $l in (tei:profileDesc/tei:langUsage/tei:language/@ident, ../tei:text/tei:body/tei:div/@xml:lang, $default-lang[. != '']) return bib:lang($l))">
            <language ident="{.}"><xsl:value-of select="."/></language>
          </xsl:for-each>
        </langUsage>
      </profileDesc>
      <revisionDesc>
        <xsl:for-each select="(tei:revisionDesc/tei:change)[position() le 3]">
          <change when="{(@when, @date, substring(string(current-date()), 1, 10))[1]}" who="{(@who, '#unknown')[1]}"><xsl:value-of select="bib:norm(.)"/></change>
        </xsl:for-each>
        <xsl:if test="not(tei:revisionDesc/tei:change)">
          <change when="{substring(string(current-date()), 1, 10)}" who="#unknown">Normalised to the Biblissima profile.</change>
        </xsl:if>
      </revisionDesc>
    </teiHeader>
  </xsl:template>

  <xsl:template match="tei:citeStructure" mode="cite">
    <citeStructure unit="{(@unit, 'textpart')[1]}" match="{@match}" use="{(@use, '@n')[1]}">
      <xsl:copy-of select="@delim"/>
      <xsl:apply-templates select="tei:citeStructure" mode="cite"/>
    </citeStructure>
  </xsl:template>

  <xsl:template name="source-desc">
    <xsl:param name="sd"/>
    <xsl:choose>
      <xsl:when test="$sd/tei:msDesc/tei:msIdentifier">
        <xsl:variable name="m" select="$sd/tei:msDesc[1]"/>
        <msDesc>
          <msIdentifier>
            <xsl:for-each select="$m/tei:msIdentifier/tei:settlement[1]"><settlement><xsl:value-of select="bib:norm(.)"/></settlement></xsl:for-each>
            <xsl:for-each select="$m/tei:msIdentifier/tei:repository[1]"><repository><xsl:value-of select="bib:norm(.)"/></repository></xsl:for-each>
            <xsl:for-each select="$m/tei:msIdentifier/tei:idno[1]"><idno type="{if (@type = ('shelfmark','urn','isbn','doi','filename')) then @type else 'shelfmark'}"><xsl:value-of select="bib:norm(.)"/></idno></xsl:for-each>
          </msIdentifier>
        </msDesc>
      </xsl:when>
      <xsl:when test="$sd/tei:biblStruct">
        <xsl:variable name="b" select="$sd/tei:biblStruct[1]//tei:monogr"/>
        <bibl>
          <xsl:for-each select="$b/tei:author[1]"><author><xsl:value-of select="bib:norm(.)"/></author></xsl:for-each>
          <title><xsl:value-of select="bib:norm(($b/tei:title)[1])"/></title>
          <xsl:for-each select="$b/tei:editor[1]"><editor><xsl:value-of select="bib:norm(.)"/></editor></xsl:for-each>
          <xsl:for-each select="$b//tei:date[1]"><date><xsl:value-of select="bib:norm(.)"/></date></xsl:for-each>
        </bibl>
      </xsl:when>
      <xsl:when test="$sd/tei:bibl">
        <xsl:apply-templates select="$sd/tei:bibl[1]" mode="bibl"/>
      </xsl:when>
      <xsl:otherwise><bibl><title><xsl:value-of select="bib:norm($sd)"/></title></bibl></xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <xsl:template match="tei:bibl" mode="bibl">
    <bibl>
      <xsl:for-each select="tei:author[1]"><author><xsl:value-of select="bib:norm(.)"/></author></xsl:for-each>
      <xsl:choose>
        <xsl:when test="tei:title"><title><xsl:value-of select="bib:norm((tei:title)[1])"/></title></xsl:when>
        <xsl:otherwise><title><xsl:value-of select="bib:norm(text())"/></title></xsl:otherwise>
      </xsl:choose>
      <xsl:for-each select="tei:editor[1]"><editor><xsl:value-of select="bib:norm(.)"/></editor></xsl:for-each>
      <xsl:for-each select="tei:date[1]"><date><xsl:value-of select="bib:norm(.)"/></date></xsl:for-each>
      <xsl:for-each select="tei:biblScope[@unit = ('volume','page','column','chapter','book','line','folio')]">
        <biblScope unit="{@unit}"><xsl:value-of select="bib:norm(.)"/></biblScope>
      </xsl:for-each>
    </bibl>
  </xsl:template>
</xsl:stylesheet>
