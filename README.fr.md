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
`xsl/common/allowed-elements.xsl` est généré depuis l'ODD. Rendu HTML : `xsl/common/biblissima-to-html.xsl` avec les feuilles séparées de `css/`.
