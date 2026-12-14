# l3689 — Υπολογιστικό Νέφος και Διαχείριση Πόρων Κατά Μήκος Νεφών
## Citizen Registry — Microsoft Azure / Terraform

Η τελική εργασία επεκτείνει την προηγούμενη RESTful Spring Boot υπηρεσία. Χρησιμοποιεί
Java 17, Ubuntu 24.04 LTS, PostgreSQL 19 (PGDG), Azure VM Image Builder, Azure Compute Gallery,
Terraform HCL και Standard Load Balancer. Η αρχική H2 και τα τοπικά tests παραμένουν διαθέσιμα.

## Αντιστοίχιση απαιτήσεων

| Απαίτηση | Υλοποίηση |
|---|---|
| Προετοιμασία (50/100) | 01-preparation: AIB templates, δύο πραγματικά custom gallery image versions, αυτόματο Run και έλεγχος |
| Εκτέλεση | 02-deployment: ακριβώς 3 application VMs και 1 PostgreSQL VM από τα images |
| Load balancing | Standard LB TCP 80→8080, backend pool με 3 NICs, HTTP health probe |
| Διασύνδεση | Ιδιωτική PostgreSQL IP, JDBC με TLS, κοινό schema |
| Κανόνες πρόσβασης | Δύο NSGs, επιτρεπόμενη client IPv4 /32, LB probes, DB 5432 μόνο από application subnet |
| Διαγραφή (μαζί με εκτέλεση 50/100) | terraform destroy στο 02-deployment και προαιρετικά στο 01-preparation |

## Αρχιτεκτονική

    REST client (επιτρεπόμενη IPv4 /32)
                |
        Standard public LB :80
                |
        +-------+-------+
        |       |       |
      APP01   APP02   APP03      10.10.1.0/24, port 8080
       .11     .12     .13
        |       |       |
        +-------+-------+
                |
          PostgreSQL 19          10.10.2.10:5432
          10.10.2.0/24

Κανένα VM δεν έχει δημόσια IP. Το NAT Gateway παρέχει ρητή εξερχόμενη πρόσβαση
για τον Azure VM Agent και ενημερώσεις. Το LB διατηρεί τη client source IP:
ο NSG επιτρέπει την επιλεγμένη client IP και ξεχωριστά το AzureLoadBalancer service tag.
Το API είναι εκπαιδευτικό, HTTP χωρίς authentication, και **μόνο για συνθετικά δεδομένα**.
Για παραγωγή απαιτούνται HTTPS, authentication, πλήρης TLS επαλήθευση DB, ασφαλής διαχείριση μυστικών,
backups, monitoring και DB HA. Εδώ το PostgreSQL sslmode=require κρυπτογραφεί αλλά δεν επαληθεύει ταυτότητα server.

## Προαπαιτούμενα

Εκτελέστε σε Bash (π.χ. Ubuntu WSL2), με Azure CLI, Terraform >=1.6, Git, curl,
OpenSSH και προαιρετικά Java 17/Maven για τοπικά tests. Χρειάζεται εκπαιδευτική Azure subscription,
quota για VM sizes στην περιοχή West Europe και δικαιώματα δημιουργίας resource groups,
resources, managed identities και role assignments (π.χ. Owner ή Contributor + User Access Administrator
στο κατάλληλο scope). Μη χρησιμοποιείτε εταιρικό production subscription.

    az login
    az account list -o table
    az account set --subscription "<SUBSCRIPTION_ID>"
    export TF_VAR_subscription_id="$(az account show --query id -o tsv)"
    for provider in Microsoft.Compute Microsoft.Network Microsoft.ManagedIdentity Microsoft.VirtualMachineImages Microsoft.Storage Microsoft.KeyVault; do
      az provider register --namespace "$provider" --wait
    done
    ssh-keygen -t ed25519 -f ~/.ssh/citizen-l3689 -C citizen-l3689

Σε αυτοματοποίηση μπορεί να χρησιμοποιηθεί service principal μέσω az login --service-principal
και ARM_CLIENT_ID, ARM_CLIENT_SECRET, ARM_TENANT_ID, ARM_SUBSCRIPTION_ID.
Μην αποθηκεύετε πραγματικά credentials ή private keys στο repository.

Ελέγξτε διαθέσιμα VM sizes και Ubuntu image:

    az vm list-skus -l westeurope --resource-type virtualMachines --size Standard_D2s_v5 -o table
    az vm list-skus -l westeurope --resource-type virtualMachines --size Standard_B2s -o table
    az vm image show -l westeurope --urn Canonical:ubuntu-24_04-lts:server:latest -o table

Οι εικόνες, build VMs, runtime VMs, LB, NAT Gateway και δίσκοι μπορεί να χρεώνονται.
Επιλέξτε εκπαιδευτική συνδρομή, ελέγξτε τις τιμές και καταστρέψτε τους πόρους μετά τη δοκιμή.

## Φάση 1 — Προετοιμασία (από τη ρίζα του Maven έργου)

    export TF_VAR_git_ref="$(git ls-remote https://github.com/mdaramas/citizen-registry-ci-cd.git refs/heads/terraform-cloud | cut -f1)"
    cd terraform/01-preparation
    terraform init
    terraform fmt -recursive
    terraform validate
    terraform plan -out=preparation.tfplan
    terraform apply preparation.tfplan
    terraform output

Το git_ref είναι πλήρες SHA, επομένως λειτουργεί και από το ZIP χωρίς .git.
Το AIB εγκαθιστά JDK 17/Maven, κάνει build το συγκεκριμένο commit, αποθηκεύει το JAR και systemd service.
Η δεύτερη εικόνα εγκαθιστά το postgresql-19 μέσω PGDG, χωρίς database cluster ή μυστικά.
Οι δύο εικόνες δημοσιεύονται σε Azure Compute Gallery ως έκδοση 1.0.0.
Το Terraform local-exec ενεργοποιεί το AIB Run και ελέγχει την επιτυχή ολοκλήρωση.
Εάν αλλάξετε κώδικα/εικόνα, πρώτα διαγράψτε την υποδομή εκτέλεσης και κατόπιν την προετοιμασία,
ή χρησιμοποιήστε νέο image_version με προσεκτικό έλεγχο του plan. Μη διαγράφετε εκδόσεις που χρησιμοποιούνται.

    az sig image-version list -g citizen-l3689-images-rg --gallery-name citizen_l3689 --gallery-image-definition citizen-app -o table
    az sig image-version list -g citizen-l3689-images-rg --gallery-name citizen_l3689 --gallery-image-definition citizen-db -o table

## Φάση 2 — Εκτέλεση

    cd ../02-deployment
    # Αντικαταστήστε με τη δική σας δημόσια IPv4 (από το σημείο δοκιμής).
    export TF_VAR_client_cidr="<PUBLIC_IPV4>/32"
    terraform init
    terraform fmt -recursive
    terraform validate
    terraform plan -out=deployment.tfplan
    terraform apply deployment.tfplan
    terraform output

Το δεύτερο μοντέλο διαβάζει τα IDs των εικόνων από το τοπικό state της προετοιμασίας.
Η βάση αποκτά cluster, χρήστη, τυχαίο password, TLS και πίνακα citizens στο cloud-init.
Τα τρία instances περιμένουν την πραγματική δημιουργία του πίνακα, έπειτα εκκινούν το cloud profile
με Hibernate validate. Η Terraform apply ολοκληρώνει τους Azure πόρους, όχι υποχρεωτικά το cloud-init.
Το HTTP probe εντάσσει μόνο healthy instances στη διανομή.

## Έλεγχοι

    RG="$(terraform output -raw resource_group)"
    IP="$(terraform output -raw public_ip)"
    az vm list -g "$RG" -d -o table
    curl --retry 30 --retry-all-errors --retry-delay 10 --fail "http://$IP/actuator/health"

Εφόσον το Azure VM Agent λειτουργεί, μπορείτε να ελέγξετε τα VM χωρίς public SSH:

    az vm run-command invoke -g "$RG" -n citizen-l3689-db-01 --command-id RunShellScript --scripts 'cloud-init status --wait; pg_lsclusters; sudo -u postgres psql -d citizensdb -c "select version();"'
    for i in 01 02 03; do
      az vm run-command invoke -g "$RG" -n "citizen-l3689-app-$i" --command-id RunShellScript --scripts 'cloud-init status --wait; systemctl is-active citizen; curl -fsS http://localhost:8080/actuator/health'
    done

Δοκιμή load balancing (κάθε curl δημιουργεί νέα σύνδεση, κατανομή βάσει hash 5-tuple,
όχι εγγυημένο round robin):

    for i in $(seq 1 30); do
      curl -fsS -D - -o /dev/null "http://$IP/actuator/health" | grep -i '^X-Instance:'
    done | sort | uniq -c

CRUD με **συνθετικά στοιχεία**:

    curl -fsS -X POST "http://$IP/api/citizens" -H 'Content-Type: application/json' \
      -d '{"idCard":"DEMO0001","firstName":"Demo","lastName":"Citizen","gender":"M","birthDate":"01-01-1990"}'
    curl -fsS "http://$IP/api/citizens/DEMO0001"
    curl -fsS -X DELETE "http://$IP/api/citizens/DEMO0001"

Από το Maven root, το console client μπορεί να συνδεθεί με:
    mvn -B -ntp clean package -DskipTests
    java -jar citizen-client/target/citizen-client-1.0.0.jar --citizen.service.base-url=http://<PUBLIC_IP>/api/citizens

Τοπικές δοκιμές (H2): mvn clean verify.

Έλεγχος HCL και Bash χωρίς Azure deployment (χρειάζεται Internet για Terraform providers):

    bash terraform/validate.sh  # από τη ρίζα του Maven έργου


## Φάση 3 — Διαγραφή

ΠΡΟΣΟΧΗ: Διαγράφονται οριστικά οι δίσκοι και όλα τα δεδομένα της εκπαιδευτικής PostgreSQL.
Επιβεβαιώστε την επιλεγμένη συνδρομή πριν από κάθε destroy. Κρατήστε τα states μέχρι την επιτυχή διαγραφή.

    cd terraform/02-deployment  # αν βρίσκεστε στη ρίζα του project
    terraform plan -destroy
    terraform destroy
    cd ../01-preparation
    terraform plan -destroy
    terraform destroy

Η δεύτερη διαγραφή αφαιρεί και τα δύο image versions μέσω του destroy provisioner πριν από το gallery.
Αν η προετοιμασία αποτύχει στη μέση και ένα build είναι tainted, το destroy provisioner του μπορεί να μην τρέξει.
Ελέγξτε πρώτα το lastRunStatus και τυχόν versions που δημιουργήθηκαν. Μόνο εφόσον δεν υπάρχουν runtime VMs,
διαγράψτε τα ορφανά versions με az sig image-version delete (ίδια RG, gallery, definition και version).
Έπειτα επαναλάβετε terraform destroy. Ελέγξτε και το τυχόν AIB staging resource group.
Μην διαγράψετε άλλα, άσχετα resource groups.

## Ασφάλεια και αναπαραγωγιμότητα

Το PostgreSQL password δημιουργείται με random_password και δεν βρίσκεται στο Git.
Ωστόσο state/plan και custom data περιέχουν το μυστικό: κρατήστε τα τοπικά με περιορισμένα
δικαιώματα (umask 077 πριν από Terraform), μην τα κοινοποιήσετε και μη δημοσιεύσετε cloud-init logs.
Η χρήση Azure Key Vault/managed identity για runtime μυστικά αποτελεί παραγωγική βελτίωση.
Η Azure CLI είναι αναγκαία τόσο για build όσο και για cleanup. Οι δύο φάκελοι έχουν ανεξάρτητο state.
Το golden image DB δεν περιέχει credentials και το app service δεν ξεκινά κατά το image build.
Η έκδοση PG19.x επιλέγεται από το PGDG κατά τη δημιουργία του image.
Για πραγματική SSH διαχείριση απαιτείται ιδιωτική πρόσβαση στο VNet (VPN/Bastion/peering, εκτός scope).
Ορίζεται προαιρετικά admin_cidr μόνο για αυτήν την πρόσβαση.

## Πηγές

- https://learn.microsoft.com/azure/virtual-machines/linux/image-builder
- https://learn.microsoft.com/azure/virtual-machines/linux/image-builder-json
- https://learn.microsoft.com/azure/load-balancer/load-balancer-overview
- https://www.postgresql.org/download/linux/ubuntu/
- https://www.postgresql.org/support/versioning/
- https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs
- https://registry.terraform.io/providers/Azure/azapi/latest/docs

## Κατάσταση επαλήθευσης

Τα μοντέλα υποδομής απαιτούν πραγματική δοκιμή terraform init/validate/plan/apply σε διαθέσιμη Azure
subscription. Δεν περιλαμβάνονται εικονικά αποτελέσματα ή screenshots εκτέλεσης. Καταγράψτε πραγματικά
outputs, status των images και VM, health checks και destroy ως αποδεικτικά αν ζητηθούν.

