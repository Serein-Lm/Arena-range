# J'ai perdu le flag Writeup

## 题目信息
- 比赛：HackDay 2022 Quals
- 类别：forensics, steganography, osint
- 分值：null
- 作者：unknown

## 解题思路

Cette épreuve de stéganographie se déroule en 7 étapes.

### Étape 1

L'énoncé dit "Il est beau notre logo n'est ce pas ?". C'est un indice : utiliser des outils de stéganographie sur l'image `hackday-512-512.jpg` qui contient un fichier `readme`. On utilise steghide :

```
steghide extract -sf hackday-512-512.jpg
```

Le `readme` extrait contient :

> Bonjour participant/participante, j'aurais bien voulu te donner le flag de cette épreuve mais je l'ai perdu dans un fichier ^^ peut-être dans un zip ? Il va falloir chercher un peu :) J'étais un peu bourré quand j'ai fait cette épreuve mais voici ce dont je me rappelle :
> BLALABLA OSINT BLABLABLA
> Hmmm ensuite il fallait prendre le premier mot de la ligne 24 des fichiers suivants :
> 682910xecoz537w3zly33pu3ow02q3r772i64pvpe63999u6ov4n2p2b0448gpzn49n68ktas0402fkz90adazd1
> <missing information>
> Puis rebelotte dans le zip :D
> Bon voilà voilà ... j'espère que tu retrouveras mon flag :)
> Cordialement, John Nix mailto@john.nix@gmx.fr

### Étape 2

"BLALABLA OSINT BLABLABLA" indique une partie d'OSINT. En prenant le premier mot de la ligne 24 des fichiers listés, on obtient la phrase :

> Le Code Est Caché Dans Le Fichier <missing information>

Il faut trouver le nom du fichier derrière `<missing information>`. L'indice "Et peut-être demander de l'aide …." combiné à l'OSINT indique qu'il faut envoyer un mail à John Nix. La réponse automatique donne des liens vers ses réseaux sociaux (Instagram, LinkedIn, Twitter).

### Étape 3

Seul le compte Twitter existe (`@JohnNixHackme`). Sur ce compte, un lien vers un fichier musical. Le fichier est une musique désagréable, mais l'information se trouve dans le spectre du son (utiliser Sonic Visualiser). Le spectre révèle le nom du fichier manquant.

### Étape 4

Dans le fichier `120a45dz45g` à la ligne 24, on obtient un code :

```
NzQgOTcgNjggMTExIDgyIDEwMSA3NiA5NyA4MyAxMTYgMTAxIDEwMyA5NyAxMTAgMTExIDM1IDEwOSAxMDggMzYgNDkgMzYgMTAyIDEwMSA1NiA5OSAxMDEgNTUgNTQgOTcgNTMgNDk=
```

C'est de la base64. Après décodage : `74 97 68 111 82 101 76 97 83 116 101 103 97 110 111 35 109 108 36 49 36 102 101 56 99 101 55 54 97 53 49`

C'est du décimal, converti en texte : `JaDoReLaStegano#ml$1$fe8ce76a51`

C'est la clé pour ouvrir l'archive `johnHacked.7z`.

### Étape 5

L'archive ouverte donne plusieurs images. L'image `readme.jpg` contient (via steghide) :

> Hey ! Tu y es presque ... Encore un peu de recherche :)
> 🎶 NEVER GONNA GIVE YOU UP 🎶
> 🎶 NEVER GONNA LET YOU DOWN 🎶
> Cordialement, John Nix mailto@john.nix@gmx.fr

Indice : fouiller dans `rick.jpg`.

### Étape 6

Récupérer tous les fichiers cachés dans les images (steghide). On obtient plein de fichiers texte SAUF une image `rick.jpg`. Dans `rick.jpg` (steghide), on obtient le fichier `fkz90adazd1_`.

### Étape 7

Dans le fichier `fkz90adazd1_`, un texte encodé :

```
fnB0Jnh7Kkx0K3doekllY2JwREhfPUNO
```

C'est du base64 : `~pt&x{*Lt+whzIecbpDH_=CN`

Encodé avec l'algorithme ROT 47 : `OAEUILY{***REDACTED***}`

Puis décodé avec un chiffre de Vigenère (clé `HACKFLAG`), connaissant le préfixe `HACKDAY{` :

**Flag final : `***REDACTED***`**

## 解题脚本

Pas de script officiel fourni. Outils utilisés : steghide, base64, CyberChef, Sonic Visualiser, ROT47, Vigenère.