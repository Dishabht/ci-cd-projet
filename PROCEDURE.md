# Procedure de publication, deploiement et retour arriere

## 1. Prerequis

Avant une publication, disposer des elements suivants :

- une version Git conforme au format `vMAJOR.MINOR.PATCH` ;
- une branche de code validee sur GitHub ;
- les tests applicatifs reussis ;
- l'autorisation `write:packages` activee pour GitHub Actions ;
- les secrets SSH et la variable `MASTER_HOST` configures par le membre C.

## 2. Creer une nouvelle version

Se placer sur la branche contenant les changements a publier :

```bash
git checkout main
git pull origin main
```

Creer ensuite un nouveau tag SemVer et le pousser :

```bash
git tag v1.0.0
git push origin v1.0.0
```

Pour une nouvelle fonctionnalite compatible, augmenter le mineur :

```bash
git tag v1.1.0
git push origin v1.1.0
```

Pour une correction, augmenter le patch :

```bash
git tag v1.0.1
git push origin v1.0.1
```

Seuls les tags commençant par `v` suivis de trois nombres sont acceptes,
par exemple `v1.0.0`.

## 3. Publier l'image Docker

Le push du tag declenche automatiquement
[`.github/workflows/release.yml`](.github/workflows/release.yml).

La sequence du workflow est :

1. recuperation du code correspondant exactement au tag ;
2. installation de Node.js et pnpm ;
3. installation des dependances ;
4. execution des tests frontaux ;
5. validation du format du tag ;
6. connexion a `ghcr.io` avec `GITHUB_TOKEN` ;
7. construction du Dockerfile ;
8. publication de l'image versionnee.

L'image publiee porte le nom suivant :

```text
ghcr.io/dishabht/ci-cd-projet:v1.0.0
```

Pour suivre la publication :

1. ouvrir le depot GitHub ;
2. ouvrir l'onglet **Actions** ;
3. selectionner **CD - Publication Docker versionnee** ;
4. verifier que les jobs `Relancer les tests` et `Publier l'image Docker`
   sont termines sans erreur.

En cas d'echec des tests, aucune image n'est construite ni publiee.

## 4. Verifier l'image publiee

Tester localement ou depuis un serveur autorise :

```bash
docker pull ghcr.io/dishabht/ci-cd-projet:v1.0.0
docker run --rm -p 8080:80 ghcr.io/dishabht/ci-cd-projet:v1.0.0
```

L'application doit repondre sur `http://localhost:8080`.

Arreter le conteneur avec `Ctrl+C`.

Pour une image publique, aucun identifiant Docker n'est necessaire.
Pour une image privee, se connecter au registry depuis la machine concernée :

```bash
echo "$GHCR_TOKEN" | docker login ghcr.io -u NOM_UTILISATEUR --password-stdin
```

## 5. Deployer une version

Le membre C utilise le workflow de deploiement ou lance directement le script
sur le serveur Docker Swarm.

Depuis une machine autorisee a se connecter au serveur :

```bash
ssh deploy@ADRESSE_SERVEUR
cd ~/ci-cd-deploy
export IMAGE=ghcr.io/dishabht/ci-cd-projet:v1.0.0
bash deploy.sh "$IMAGE"
```

Le script :

- télécharge l'image ;
- deploie la stack `ci-cd` ;
- utilise l'image exacte du tag ;
- attend la fin de la mise a jour ;
- vérifie que 3 replicas sont actifs ;
- vérifie que le service répond en HTTP ;
- refuse le deploiement si l'image ou le statut final est incorrect.

Docker Swarm utilise une mise a jour progressive avec 1 replica à la fois.
La configuration conserve `start-first` pour maintenir temporairement les
anciennes replicas pendant le démarrage des nouvelles.

## 6. Verifier le deploiement

Sur le serveur Docker Swarm :

```bash
docker stack services ci-cd
docker service inspect ci-cd_app \
  --format '{{.Spec.TaskTemplate.ContainerSpec.Image}}'
docker service inspect ci-cd_app \
  --format '{{.UpdateStatus.State}}'
```

Verifications attendues :

- `REPLICAS` affiche `3/3` ;
- l'image affiche la version voulue ;
- l'état affiche `completed` ou est vide ;
- le site répond en HTTP sur l'adresse du serveur.

Test HTTP depuis le serveur :

```bash
curl -4 --noproxy '*' -I http://127.0.0.1/
```

## 7. Effectuer un retour arriere

Pour revenir a une version deja publiée, choisir son tag existant :

```text
ghcr.io/dishabht/ci-cd-projet:v1.0.0
```

Verifier que le tag existe sur GitHub et que l'image correspondante reste
presente dans GHCR.

Lancer ensuite explicitement le deploiement de cette ancienne version :

```bash
ssh deploy@ADRESSE_SERVEUR
cd ~/ci-cd-deploy
bash deploy.sh ghcr.io/dishabht/ci-cd-projet:v1.0.0
```

Ne jamais utiliser `latest` comme cible de retour arriere : `latest` ne garantit
pas quelle version sera reprise.

Si l'image est toujours presente dans GHCR et que Docker Swarm peut la
telecharger, le service est remis a jour vers cette version.

Le script affiche une erreur si :

- l'image demandee n'a pas ete telechargee ;
- le service conserve une autre image ;
- Docker Swarm indique un etat de mise a jour non termine ;
- le nombre de replicas n'est pas égal à `3/3` ;
- l'application ne répond plus en HTTP.

Le rollback automatique Docker Swarm reste egalement configure dans
`compose.yml` : en cas d'echec pendant la mise a jour, Swarm tente de revenir
a la configuration precedente.
