# Gouvernance et audit Azure

Ce module met en œuvre l’US-001. Il crée le point de collecte d’audit et le
budget de la Landing Zone, avant les composants réseau et AKS.

```text
Souscription Azure
├─ Activity Log (8 catégories)
│  └─ Log Analytics Workspace law-alz-ops-dev-frc
│     ├─ logs opérationnels : 30 jours
│     └─ AzureActivity : 90 jours
└─ Budget mensuel (tags project + environment + cost-center)
   └─ alertes réelles : 50 / 75 / 90 / 100 %
   └─ alertes prévisionnelles : 75 / 90 / 100 %
```

Le budget est créé au niveau de la souscription mais filtré avec les trois tags
de la Landing Zone. Il couvrira ainsi les futurs coûts AKS, WAF et réseau tant
qu’ils respectent les tags obligatoires ; il ne couvre pas les ressources non
taguées ou étrangères à la plateforme.

L’accès aux requêtes du workspace reste piloté par les rôles accordés au
workspace : avoir accès à une ressource ne donne pas automatiquement accès à
ses logs. Les accès réseau publics de Log Analytics sont temporaires pour ce
bootstrap ; ils seront désactivés lorsque la zone réseau et Azure Monitor
Private Link seront en place.

## Préparation locale

Le backend est celui déjà créé par `bootstrap/tfstate`, mais cette racine utilise
une clé d’état distincte : `governance/terraform.tfstate`.

```bash
cp backend.hcl.example backend.hcl
cp terraform.tfvars.example terraform.tfvars
```

Dans `backend.hcl`, remplacer le nom du Storage Account par celui créé au
bootstrap. Dans `terraform.tfvars`, renseigner :

- une date `budget_start_date` égale au premier jour du mois courant ou futur ;
- les adresses validées dans `budget_alert_emails`.

Ces deux fichiers restent locaux et sont ignorés par Git.

## Vérification et application

```bash
terraform init -backend-config=backend.hcl
terraform fmt -check
terraform validate
terraform plan -out=tfplan

# seulement après revue du plan et approbation explicite :
terraform apply tfplan
```

Après l’application, prouver la collecte avec une requête Log Analytics sur la
table `AzureActivity`. Les événements peuvent nécessiter quelques minutes avant
d’apparaître. Les catégories de diagnostics d’AKS, Key Vault, ACR, Front Door
et du pare-feu seront ajoutées dans leurs modules respectifs, pour éviter
d’activer des journaux inutiles avant que les ressources existent.
