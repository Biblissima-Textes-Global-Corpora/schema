# Profil TEI Biblissima

Un schéma TEI restrictif pour les textes anciens et médiévaux. Il dit ce qu'on peut, et ce qu'on ne peut pas, mettre dans un fichier.

**Tout vient d'un seul fichier : [`odd/biblissima.odd`](odd/biblissima.odd).** Il contient la documentation (français et anglais),
le schéma (éléments, modèles de contenu, attributs, règles Schematron) et les exemples. On en construit :

- le schéma : `out/biblissima.rng` et `out/biblissima.sch` ;
- le site de documentation (français et anglais) dans `_site/`, avec un arbre navigable « ce qui est permis, et où » et un outil
  qui génère une feuille XSL de départ pour votre propre corpus.

## Construire

```
make venv    # une fois (environnement Python ; Java n'est nécessaire que pour jing dans les tests)
make         # schéma + site
make test
make serve   # aperçu sur http://127.0.0.1:8080
```

Tout ce dont la construction a besoin (feuilles TEI, source TEI P5, XSLT Schematron, jing) est dans `vendor/`.

## Modifier le schéma

- Chaque choix d'encodage est une `<div type="choice">` avec un texte français et un texte anglais, des exemples et un `<specGrp>` qui contient sa spécification exacte.
- Le `<schemaSpec>` à la fin de l'ODD active les choix. **Pour désactiver un choix, ou le remettre à plus tard, mettez sa ligne `<specGrpRef>` en commentaire**
  (par exemple `<!-- FOR LATER: <specGrpRef target="#spec.editorial.app"/> -->`). L'apparat critique est désactivé de cette façon.
- Les messages Schematron s'écrivent « français / English ». Les textes de documentation existent dans les deux langues (`xml:lang`) ; les tests vérifient qu'aucun ne manque.

## Adaptateurs

`xsl/common/normalize.xsl` transforme un fichier TEI vers le profil (en-tête, listes fermées, attributs non déclarés supprimés, règles appliquées) ;
`xsl/adapters/` contient une feuille par corpus pour ce qui lui est propre. Le site a une page qui génère un adaptateur de départ à partir d'un échantillon de votre XML.
Des modules dans `xsl/modules/` peuvent être importés par un adaptateur : `lists-to-notes.xsl` transforme les `listPerson` / `listPlace` de l'en-tête (et les mentions `persName ref="#id"`) en une note placée à côté de la première mention de chaque personne ou lieu.

Le normaliseur travaille en deux passes : `common/normalize.xsl` (en-tête, listes fermées, filtrage des attributs, duos) puis `common/repair.xsl` (modèles de contenu : les notes et sauts de ligne qu'un endroit refuse passent après leur hôte, les blocs dans un `p` le coupent, le texte libre d'un `div` va dans un `ab`, les blocs après un `div` entrent dans celui-ci). Les duos gardent une lecture et sa balise : `sic`+`corr` → `corr`, `orig`+`reg`/`norm` → `reg`, `abbr`+`expan` → `expan`. Les schémas de citation restent équivalents pour HookTest : tout `refsDecl/citeStructure` est conservé, `cRefPattern` est converti en `citeStructure`, les racines `xml:base` sont supprimées et `@match`/`@use` suivent les valeurs normalisées.

Vérifier un corpus de bout en bout (adaptateur, RNG, Schematron, équivalence HookTest ; nécessite [HookTest v2](https://github.com/cllg-project/hooktest) dans `../hooktest2/env` ou `$HOOKTEST_ENV`) :

```
.venv/bin/python scripts/check_corpus.py <corpus> --n 30     # échantillon ;  --all pour tous les fichiers
.venv/bin/python scripts/hooktest_equiv.py avant.xml apres.xml
```
`xsl/common/allowed-elements.xsl` est généré depuis l'ODD. Rendu HTML : `xsl/common/biblissima-to-html.xsl` avec les feuilles séparées de `css/`.

## Vue de lecture (preuve de concept)

`reader/` affiche des textes adaptés au profil avec le design de poc-front (`tokens.css`, `base.css`) : une XSL
(`reader/xsl/reader.xsl`), une feuille de style (`reader/assets/reader.css`) et un petit script. 16 exemples tirés des
dépôts (théâtre, vers et prose grecs et latins, textes en français médiéval et ibériques, transcriptions de manuscrits,
fragments) sont listés dans `reader/samples.json` ; leur TEI adapté est dans `reader/samples/`. Corrections, régularisations,
abréviations, texte restitué, lacunes, ajouts, suppressions, didascalies et notes sont marqués dans le texte et expliqués
dans une colonne marginale ; une légende permet de passer d'une occurrence à la suivante (‹ ›).

    make reader          # construit reader/site (ouvrir reader/site/index.html, ou `make serve-reader`)
    make reader ADAPT=--adapt   # relance d'abord les adaptateurs depuis corpora/

Le profil ne garde qu'une leçon par paire, la marge dit donc « corrigé » ou « développé » sans montrer l'original.
