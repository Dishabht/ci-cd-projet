# ---------- Étape 1 : je construis le front ----------
# Je pars d'une image qui contient déjà Node.js
FROM node:24-alpine AS build

# J'installe pnpm, le gestionnaire de paquets utilisé par le projet
RUN npm install -g pnpm@12.8.1

# Je me place dans le dossier /app de l'image
WORKDIR /app

# Je copie tout le projet dans l'image
COPY . .

# J'installe les dépendances exactement comme dans le pnpm-lock.yaml
RUN pnpm install --frozen-lockfile

# Je lance le build du front, ce qui crée le dossier services/front/dist
RUN pnpm --filter front run build-only

# ---------- Étape 2 : je sers le site avec nginx ----------
# Je pars d'une image nginx (un serveur web léger)
FROM nginx:alpine

# Je copie seulement le résultat du build dans le dossier servi par nginx
COPY --from=build /app/services/front/dist /usr/share/nginx/html

# Mon site est accessible sur le port 80
EXPOSE 80

# Je supprime volontairement la page d'accueil pour tester le rollback
RUN rm /usr/share/nginx/html/index.html