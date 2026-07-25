# Décision d’architecture réseau — Landing Zone SOFT IT

> Statut : proposé pour validation dans [US-004](https://github.com/aktraiser/landing-zone/issues/4).
> Cette décision ne crée aucun VNet. La création Terraform appartient à l’US-005.

## Décision

La plateforme centrale SOFT IT utilisera un VNet dédié de développement,
`vnet-alz-platform-dev-frc`, avec l’espace d’adressage `10.64.0.0/16`.

AKS sera un cluster privé. Son trafic sortant sera forcé par une route définie
par l’utilisateur (UDR) vers Azure Firewall : **Basic en développement**,
**Standard en production**. Le trafic entrant public ne passera pas par le VNet
: Azure Front Door Premium et son WAF seront ajoutés uniquement quand un front
Web/widget/API public sera activé ; ils atteindront alors une origine privée.

```mermaid
flowchart LR
    Internet[Utilisateurs Web / Teams / Slack]
    AFD[Azure Front Door Premium + WAF - US-009]
    PLS[Private Link Service]
    GW[Agentgateway interne sur AKS]
    AKS[AKS privé]
    FW[Azure Firewall Basic dev / Standard prod]
    InternetServices[Azure APIs et Internet autorisés]
    PE[Private Endpoints : ACR, Key Vault, données]
    DNS[Azure Private DNS]

    Internet -->|HTTPS 443| AFD
    AFD -->|Private Link| PLS
    PLS -->|HTTPS / gRPC| GW
    GW --> AKS
    AKS -->|UDR 0.0.0.0/0| FW
    FW -->|règles FQDN et réseau| InternetServices
    AKS -->|privé| PE
    DNS --> PE
    AKS --> DNS
```

## Vérification de l’espace IP

Le 24 juillet 2026, l’inventaire de la souscription Azure ne contient aucun
VNet. `10.64.0.0/16` ne chevauche donc aucune plage Azure existante de cette
souscription.

Cette validation est limitée à la souscription : avant tout VPN, ExpressRoute
ou peering avec un réseau client/corporate, l’équipe devra faire valider cette
plage par l’IPAM concerné. Sans cette validation externe, aucune connectivité
hybride ne sera créée.

## Plan de sous-réseaux réservé

| Sous-réseau | CIDR | Rôle | Décision |
|---|---:|---|---|
| `AzureFirewallSubnet` | `10.64.0.0/26` | Azure Firewall | Créé en US-005 ; ce nom et ce `/26` sont imposés par Azure |
| `AzureFirewallManagementSubnet` | `10.64.0.64/26` | Management NIC / forced tunneling futur | Créé en US-005 ; Azure Firewall Basic y utilise sa Management NIC par conception |
| `snet-aks-system` | `10.64.2.0/23` | Nœuds système AKS | Créé en US-005 |
| `snet-aks-user` | `10.64.4.0/22` | Nœuds et workloads applicatifs AKS | Créé en US-005 |
| `snet-private-endpoints` | `10.64.8.0/24` | Endpoints privés PaaS | Créé en US-005 |
| `snet-private-link-service` | `10.64.9.0/24` | Origines privées exposées à Front Door | Créé seulement avec US-009 |
| `snet-app-gateway-reserved` | `10.64.10.0/24` | Réserve pour Application Gateway v2 | Non créé ; Front Door/WAF est le choix initial |
| `snet-shared-services` | `10.64.11.0/24` | Agents CI privés ou services d’administration | Réservé |
| Réserve d’extension | `10.64.16.0/20` | Nouveaux pools ou services | Non attribuée |

Le dimensionnement AKS suppose Azure CNI Overlay, à confirmer au moment de
l’US-007 : les pods n’épuisent alors pas les IP du VNet. Les deux subnets AKS
restent distincts afin de séparer les composants critiques des workloads IA et
de permettre des politiques et routes évolutives.

## Sortie Internet : Azure Firewall par environnement

| Choix | Décision | Justification |
|---|---|---|
| SKU développement | Azure Firewall **Basic** | Contrôle egress centralisé à un coût compatible avec un environnement d’apprentissage |
| SKU production | Azure Firewall **Standard** | Règles FQDN réseau tous protocoles, proxy DNS, DNS personnalisé, catégories web et threat intelligence en deny |
| Egress AKS | `userDefinedRouting` + route `0.0.0.0/0` vers l’IP privée du Firewall | Une seule sortie contrôlée ; AKS ne crée pas d’IP publique sortante |
| Règles initiales | deny-by-default, puis allow-list AKS, Azure Container Registry, Key Vault, Azure Monitor, Entra ID, dépôts et LLM autorisés | Réduire l’exfiltration et rendre chaque ouverture justifiable |
| IP publiques du Firewall | Basic dev : **deux obligatoires** — une data-path et une pour la Management NIC. Standard prod : une data-path au départ, capacité revue selon le risque de SNAT exhaustion | La Management NIC obligatoire de Basic exige sa propre IP publique |
| TLS inspection | non au MVP | Elle exigerait une PKI, la distribution d’un certificat de confiance et une analyse juridique ; Premium sera une décision distincte |
| NAT Gateway | non | Azure Firewall assure le SNAT de sortie ; ajouter un NAT Gateway créerait un chemin concurrent |

### Contrôles disponibles par SKU

| Contrôle | Basic dev | Standard prod |
|---|---|---|
| Filtrage applicatif FQDN (SNI) HTTPS/SQL | Oui | Oui |
| Tags FQDN et service Azure | Oui | Oui |
| Threat intelligence | Alerte | Alerte ou deny |
| Filtrage FQDN réseau, tous protocoles | Non | Oui |
| DNS proxy et DNS personnalisé | Non | Oui |
| Web categories | Non | Oui, au niveau FQDN |
| TLS inspection, URL complète, IDPS | Non | Non — Firewall Premium uniquement |

### Coût et approbation financière

Les chiffres ci-dessous sont une photographie de l’API Azure Retail Prices,
région France Central, USD, le 25 juillet 2026. Ce ne sont ni un devis ni une
limite de dépense : l’offre SOFT IT et le calculateur Azure feront foi avant un
apply.

| Scénario | Fixe mensuel estimé | Variables à ajouter |
|---|---:|---|
| Firewall Basic seul | ~288 $ (`0,395 $/h × 730 h`) | `0,065 $/GB` traité |
| Firewall Standard seul | ~912 $ (`1,25 $/h × 730 h`) | `0,016 $/GB` traité et éventuel prescaling |
| Firewall Basic + Front Door Premium | ~618 $ | Requêtes et bande passante Front Door |
| Firewall Standard + Front Door Premium | ~1 242 $ | Données Firewall, requêtes/bande passante et éventuel prescaling |

Le budget actuel de 150 € est une baseline d’audit, pas une autorisation de
déployer le Firewall. L’US-005 ne sera appliquée qu’après hausse explicite du
budget à **450 € / mois** pour le Firewall Basic de développement. Avant AKS,
PaaS et Front Door Premium, une nouvelle estimation et une seconde hausse de
budget sont obligatoires.

Le prescaling Standard/Premium ajoute un coût par Capacity Unit Hour lorsqu’il
est configuré ; il ne sera pas activé au MVP. Le coût fixe et les frais de
traitement restent donc les hypothèses initiales à surveiller.

### Décision d’immuabilité et d’exploitation

- La table de routes et la route `0.0.0.0/0` vers le Firewall seront créées dans
  l’US-005, avant AKS. AKS sera créé ultérieurement avec
  `outbound_type = userDefinedRouting`.
- Le subnet `AzureFirewallManagementSubnet` sera créé dès l’US-005. Azure
  Firewall Basic y utilise une Management NIC par conception. Si un Firewall
  Standard/Premium existant doit plus tard l’activer, un arrêt/redémarrage et une
  fenêtre de maintenance seront nécessaires : ce n’est pas une simple
  modification sans impact.
- Le forced tunneling n’est pas retenu au MVP. Il sera réévalué uniquement avec
  un besoin hybride ou contractuel explicite.

## Ingress public futur : Front Door Premium uniquement

Front Door Standard ne supporte pas Private Link vers une origine. Lorsqu’un
front public sera activé, l’US-009 déploiera obligatoirement la chaîne suivante :

```text
Internet → Azure Front Door Premium + WAF → Private Link Service
         → Azure Load Balancer Standard interne → Service Agentgateway AKS
```

L’origine restera non publique. La demande de connexion Private Endpoint créée
par Front Door devra être approuvée ; Front Door Premium ne partagera pas un
origin group entre une origine publique et une origine Private Link.

## DNS privé

Le VNet utilisera Azure-provided DNS au MVP. Aucune zone privée ne sera créée
« au cas où » : chaque zone sera ajoutée avec le PaaS qui la consomme et liée au
VNet par Terraform.

| Besoin | Zone privée attendue | Moment |
|---|---|---|
| API server AKS privé | `privatelink.francecentral.azmk8s.io` | US-007, si zone AKS gérée par la plateforme |
| Azure Container Registry privé | `privatelink.azurecr.io` | US-006 |
| Key Vault privé | `privatelink.vaultcore.azure.net` | US-006 |
| Stockage objet privé | `privatelink.blob.core.windows.net` | US-006 / données |
| PostgreSQL privé | `privatelink.postgres.database.azure.com` | US-006 / données |

Le backend Terraform reste temporairement accessible depuis le poste de
bootstrap, à travers son firewall IP. Il ne recevra un Private Endpoint que
lorsque le runner Azure DevOps disposera d’un chemin privé ; le rendre privé
aujourd’hui casserait le bootstrap local.

## Matrice des flux

| Source | Destination | Flux | Contrôle | Justification |
|---|---|---|---|---|
| Internet | Front Door + WAF | HTTPS 443 | WAF, règles managées, rate limit | Distribution Web, widget et API |
| Front Door | Origine privée Agentgateway | HTTPS / gRPC | Private Link, aucune IP publique de l’origine | Entrée applicative unique |
| AKS | Azure Firewall | Tout egress via UDR | Route `0.0.0.0/0`, NSG de subnet | Aucun chemin de sortie direct |
| Azure Firewall | Azure/Microsoft/Internet | TLS 443, ports AKS nécessaires | Règles FQDN, tags Azure et journalisation | Dépendances cluster et applications validées |
| AKS | PaaS privé | TLS 443, PostgreSQL 5432, Redis selon service | Private Endpoint, Private DNS, NSG ciblé | Secrets, images et données sans Internet |
| Opérateurs autorisés | API AKS privée | HTTPS 443 | Entra ID + accès réseau privé (VPN/Bastion à décider) | Administration, jamais depuis Internet public |
| Azure DevOps | Azure Resource Manager | HTTPS 443 | OIDC Entra, RBAC minimal | Plan et apply sans secret durable |

Un NSG reste utile pour segmenter les subnets, mais il ne filtrera pas les FQDN
AKS : ces destinations n’ont pas d’IP stables. Le filtrage egress d’AKS est donc
porté par le Firewall et l’UDR, non par une liste d’IP dans un NSG.

## Conséquences pour l’US-005

L’US-005 pourra créer seulement : le Resource Group réseau, le VNet, les deux
subnets Firewall, les subnets AKS et Private Endpoints, des NSG minimaux, la
table de routes et sa route `0.0.0.0/0`, les **deux IP publiques Standard du
Firewall Basic** (`data-path` et `management`), le Firewall Basic et les liens
DNS requis. Elle ne créera pas AKS, Front Door, WAF, ACR ou Key Vault.

L’apply de l’US-005 exigera l’approbation explicite de la hausse du budget à
450 € / mois. Si cette approbation n’est pas donnée, le VNet pourra être créé
sans Firewall mais aucun cluster AKS ne devra y être déployé tant que la
stratégie egress ne sera pas réellement appliquée.

## Références

- [Sous-réseaux Azure et tailles minimales](https://learn.microsoft.com/en-us/azure/networking/design-guide/vnets-subnets)
- [AKS avec UDR et egress contrôlé](https://learn.microsoft.com/en-us/azure/aks/egress-udr)
- [Filtrer l’egress AKS avec Azure Firewall](https://learn.microsoft.com/en-gb/azure/aks/limit-egress-traffic)
- [AKS privé et DNS privé personnalisé](https://learn.microsoft.com/fr-fr/azure/aks/private-clusters)
- [Comparaison des SKU Azure Firewall](https://learn.microsoft.com/en-ie/azure/firewall/choose-firewall-sku)
- [Déployer Azure Firewall Basic et sa Management NIC](https://learn.microsoft.com/en-us/azure/firewall/deploy-firewall-basic-portal-policy)
- [Modèle de facturation Azure Firewall](https://azure.microsoft.com/en-us/pricing/details/azure-firewall/)
- [Prescaling Azure Firewall](https://learn.microsoft.com/en-us/azure/firewall/prescaling)
- [Front Door : comparaison des coûts](https://learn.microsoft.com/en-us/azure/frontdoor/understanding-pricing)
- [Front Door Premium vers un Load Balancer interne](https://learn.microsoft.com/en-us/azure/frontdoor/standard-premium/how-to-enable-private-link-internal-load-balancer)
