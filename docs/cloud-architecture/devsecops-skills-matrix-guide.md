# Matriks Skill & Panduan Kompetensi DevSecOps (Java/Spring, Jenkins, Golang, Alibaba Cloud & AWS)

Panduan praktis dan peta kompetensi teknis untuk peran **DevSecOps / Application & Cloud Security Engineer** yang mencakup empat pilar skill utama: **Java/Spring Security**, **Jenkins/CI-CD Hardening & DevSecOps Pipeline**, **Golang Secure Code Review**, serta **Cloud Security (Alibaba Cloud & AWS: IAM, Network, Secrets)**.

---

## Daftar Isi

1. [Ringkasan Matriks Skill & Level yang Dibutuhkan](#1-ringkasan-matriks-skill--level-yang-dibutuhkan)
2. [Java / Spring — Secure Code Review & Spring Security (Wajib)](#2-java--spring--secure-code-review--spring-security-wajib)
3. [Jenkins / CI-CD — Hardening & DevSecOps Pipeline (Wajib)](#3-jenkins--ci-cd--hardening--devsecops-pipeline-wajib)
4. [Golang — Membaca Kode & Secure Code Review (Nice-to-Have sampai Wajib)](#4-golang--membaca-kode--secure-code-review-nice-to-have-sampai-wajib)
5. [Cloud (Alibaba Cloud / AWS) — IAM, Network, & Secrets (Wajib)](#5-cloud-alibaba-cloud--aws--iam-network--secrets-wajib)
6. [Checklist Kesiapan & Evaluasi Level Kompetensi](#6-checklist-kesiapan--evaluasi-level-kompetensi)

---

## 1. Ringkasan Matriks Skill & Level yang Dibutuhkan

| Skill | Level yang Dibutuhkan | Prioritas | Fokus Utama di Lapangan |
| :--- | :--- | :--- | :--- |
| **Java / Spring** | Bisa *code review* dan paham **Spring Security** | **Wajib** | Menemukan celah auth/authz, injection, deserialization, dan salah konfigurasi Spring Boot/Security sebelum rilis. |
| **Jenkins / CI-CD** | Bisa *hardening* dan membuat **DevSecOps pipeline** | **Wajib** | Mengamankan server/agent/kredensial Jenkins serta membangun *automated security gates* (SAST, SCA, Secret, Container, IaC, DAST). |
| **Golang** | Bisa baca dan *review* | **Nice-to-have sampai Wajib** | Memahami alur microservice/API/CLI Go, meninjau PR keamanan (SQLi, SSRF, command injection, TLS, concurrency), dan validasi temuan `gosec`/`govulncheck`. |
| **Cloud (Alibaba / AWS)** | **IAM, Network, Secrets** | **Wajib** | Menerapkan *least privilege* (IAM/RAM + STS/OIDC), segmentasi VPC/SG & IMDS hardening, serta manajemen secret & enkripsi KMS tanpa *hardcoded credentials*. |

---

## 2. Java / Spring — Secure Code Review & Spring Security (Wajib)

Sebagai DevSecOps/AppSec, Anda tidak wajib menjadi *principal backend developer* Java, tetapi **wajib mampu membaca kode Spring Boot, memahami alur filter Spring Security, dan memberikan rekomendasi perbaikan konkret saat *code review***.

### A. Konsep Spring Security yang Wajib Dipahami

1. **`SecurityFilterChain` & Urutan Filter**:
   - Memahami bagaimana request HTTP melewati rantai filter (CORS → CSRF → Authentication → Authorization → Controller).
   - Memastikan aturan `requestMatchers` menerapkan **deny-by-default** (`.anyRequest().authenticated()`), bukan `.permitAll()` yang terlalu longgar.
2. **Authentication vs Authorization (RBAC & Ownership / IDOR)**:
   - Mengaktifkan *Method Security* (`@EnableMethodSecurity`) dan memverifikasi anotasi `@PreAuthorize("hasRole('ADMIN') or #userId == authentication.principal.id")`.
   - Mencegah **IDOR / BOLA** (user A mengakses data milik user B hanya dengan mengganti `id` di path/query).
3. **JWT & Session Management**:
   - Memastikan verifikasi *signature* dilakukan dengan benar (tolak algoritma `none`, pisahkan kunci RS256 public/private, hindari secret HS256 yang pendek/hardcoded).
   - Memastikan `SessionCreationPolicy.STATELESS` untuk REST API berbasis token, serta validasi `exp`, `iss`, dan mekanisme revokasi/refresh token.
4. **CSRF & CORS Configuration**:
   - Jangan menonaktifkan CSRF secara sembarangan pada aplikasi berbasis *session cookie*.
   - Pada CORS, hindari kombinasi berbahaya: `allowedOrigins("*")` + `allowCredentials(true)` atau refleksi header `Origin` tanpa *allowlist*.
5. **Password Hashing**:
   - Wajib menggunakan algoritma *adaptive hashing* (`BCryptPasswordEncoder` atau `Argon2PasswordEncoder`), **dilarang** `MD5`, `SHA-1`, `SHA-256` polos, atau `NoOpPasswordEncoder`.

### B. Kerentanan Umum Java / Spring saat Code Review

| Kerentanan | Pola Berbahaya (Red Flag) | Pola Aman (Rekomendasi Review) |
| :--- | :--- | :--- |
| **SQL Injection** | String concatenation di `JdbcTemplate` / `@Query(..., nativeQuery = true)` (`"SELECT * FROM users WHERE name = '" + input + "'"`) | Gunakan *Parameterized Query* / *Named Parameters* (`:name` atau `?`) via Spring Data JPA / `PreparedStatement`. |
| **Broken Access Control / IDOR** | Controller langsung mengambil `findById(id)` tanpa cek apakah data milik user yang sedang login | Validasi kepemilikan di *service/repository* (`findByIdAndOwnerId(id, currentUserId)`) + `@PreAuthorize`. |
| **SpEL Injection** | Memasukkan input user langsung ke `SpelExpressionParser` | Hindari evaluasi ekspresi dari input user; jika terpaksa, gunakan `SimpleEvaluationContext` (bukan `StandardEvaluationContext`). |
| **Insecure Deserialization** | `ObjectInputStream.readObject()`, Jackson `enableDefaultTyping()` / `activateDefaultTyping()` dengan `Object.class` | Hindari Java native serialization untuk data untrusted; gunakan JSON DTO dengan tipe konkret tanpa *polymorphic default typing*. |
| **Actuator Exposure** | `management.endpoints.web.exposure.include=*` terbuka ke publik (`/actuator/env`, `/heapdump`, `/mappings`) | Ekspos hanya `health`/`prometheus`, pisahkan port internal, dan lindungi dengan autentikasi. |
| **Mass Assignment** | Menggunakan Entity JPA langsung sebagai `@RequestBody` di Controller (attacker bisa menyisipkan field `role="ADMIN"` atau `balance`) | Gunakan **DTO terpisah** untuk request/response dengan validasi `@Valid` (Bean Validation). |
| **SSRF & XXE** | `RestTemplate`/`WebClient` memanggil URL langsung dari input user; `DocumentBuilderFactory` tanpa menonaktifkan DTD/External Entity | Validasi *allowlist* host/skema & blokir IP privat/metadata; nonaktifkan `disallow-doctype-decl` pada XML parser. |
| **Dependency CVE (SCA)** | Versi Spring Boot, Log4j, Jackson, atau SnakeYAML lawas yang rentan RCE | Pastikan `pom.xml`/`build.gradle` terpantau SCA (Trivy/Dependency-Check/OWASP Dep-Track) dan rutin di-patch. |

### C. Contoh Cepat Review Spring Security (`SecurityFilterChain`)

```java
// CONTOH AMAN (Spring Security 6+)
@Configuration
@EnableWebSecurity
@EnableMethodSecurity
public class SecurityConfig {

    @Bean
    public SecurityFilterChain filterChain(HttpSecurity http, JwtAuthFilter jwtFilter) throws Exception {
        return http
            .csrf(csrf -> csrf.disable()) // Hanya aman untuk API stateless murni (tanpa cookie auth)
            .cors(cors -> cors.configurationSource(strictCorsSource())) // Allowlist domain eksplisit
            .sessionManagement(sm -> sm.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(auth -> auth
                .requestMatchers("/api/v1/auth/login", "/actuator/health").permitAll()
                .requestMatchers("/api/v1/admin/**").hasRole("ADMIN")
                .anyRequest().authenticated() // Deny-by-default
            )
            .addFilterBefore(jwtFilter, UsernamePasswordAuthenticationFilter.class)
            .headers(headers -> headers
                .contentSecurityPolicy(csp -> csp.policyDirectives("default-src 'self'"))
                .frameOptions(frame -> frame.deny())
            )
            .build();
    }
}
```

---

## 3. Jenkins / CI-CD — Hardening & DevSecOps Pipeline (Wajib)

Jenkins sering menjadi target bernilai tinggi (*crown jewel*) karena memegang akses ke source code, container registry, dan kredensial deploy produksi. Level **wajib** mencakup dua hal: **mengamankan Jenkins itu sendiri (*hardening*)** dan **membangun DevSecOps pipeline yang terotomasi**.

### A. Checklist Hardening Jenkins

1. **Isolasi Controller & Agent (Wajib!)**:
   - Set **Number of executors pada Built-in Node (Controller) = `0`**. Jangan pernah menjalankan job build di mesin Controller agar kode/skrip build tidak bisa membaca direktori `JENKINS_HOME` (tempat file secret & master key tersimpan).
   - Gunakan **Ephemeral Agents** (Docker / Kubernetes Pod Agent) yang langsung dihancurkan setelah satu job selesai, agar tidak ada sisa artefak/secret dari build sebelumnya.
2. **Autentikasi, Otorisasi (RBAC), & Proteksi Akses**:
   - Matikan *anonymous read access* dan *allow users to sign up*.
   - Integrasikan login dengan SSO/IdP (OIDC, SAML, atau LDAP/AD) dan aktifkan **Role-Based Authorization Strategy** (pisahkan role Admin, Maintainer, Developer, Read-Only).
   - Aktifkan **CSRF Protection (Default Crumb Issuer)** dan **Agent-to-Controller Access Control**.
3. **Manajemen Kredensial & Secret**:
   - Simpan semua kredensial lewat **Jenkins Credentials Plugin** atau tarik secara dinamis saat runtime dari **HashiCorp Vault / AWS Secrets Manager / Alibaba Cloud KMS**.
   - Selalu gunakan blok `withCredentials` (secret otomatis di-mask di console output) dan hindari interpolasi string Groovy double-quote (`sh "curl -H 'Authorization: ${TOKEN}'"`) — gunakan single-quote (`sh 'curl -H "Authorization: $TOKEN"'`) agar secret tidak terbocor di log atau process list.
4. **Script Security & Proteksi Untrusted PR**:
   - Jangan menonaktifkan **Groovy Sandbox**. Tinjau secara ketat setiap permintaan *In-Process Script Approval*.
   - Jangan menjalankan pipeline otomatis menggunakan kredensial sensitif untuk Pull Request yang berasal dari fork eksternal/untrusted.
5. **Transport, Plugin, & Audit**:
   - Jalankan Jenkins di belakang Reverse Proxy (Nginx/ALB) dengan **HTTPS/TLS 1.2+** dan batasi akses UI/webhook hanya via VPN/IP internal.
   - Audit dan perbarui Jenkins LTS serta plugin secara berkala (hapus plugin tidak terpakai; cek *Jenkins Security Advisory*).
   - Aktifkan **Audit Trail Plugin** dan kirim log ke SIEM.

### B. Arsitektur DevSecOps Pipeline di Jenkins

```text
[ Git Push / PR ]
       │
       ▼
  1. Checkout & Secret Scan  (Gitleaks / TruffleHog)      ──► Fail jika ada API key / password
       │
       ▼
  2. SAST & Code Quality     (Semgrep / SonarQube / gosec)──► Fail pada Critical/High security issue
       │
       ▼
  3. SCA & SBOM              (Trivy fs / Dependency-Check / govulncheck)
       │
       ▼
  4. Build & Unit Test       (Maven/Gradle/Go build di Ephemeral Agent)
       │
       ▼
  5. Container & IaC Scan    (Trivy image + Checkov/Trivy config) ──► Sign image (Cosign)
       │
       ▼
  6. Deploy Staging + DAST   (OWASP ZAP / Nuclei)
       │
       ▼
  7. Approval Gate & Deploy Production (Immutable Artifact + Signed Image)
```

### C. Contoh `Jenkinsfile` Declarative DevSecOps Pipeline

```groovy
pipeline {
    agent {
        label 'ephemeral-docker-agent' // DILARANG jalan di built-in controller
    }

    options {
        disableConcurrentBuilds()
        timestamps()
        timeout(time: 30, unit: 'MINUTES')
        ansiColor('xterm')
    }

    environment {
        IMAGE_REPO = 'registry.company.internal/app/payment-service'
        IMAGE_TAG  = "${env.GIT_COMMIT.take(8)}"
    }

    stages {
        stage('1. Secret Scanning') {
            steps {
                sh 'gitleaks detect --source . --no-git --redact --exit-code 1'
            }
        }

        stage('2. SAST & SCA') {
            parallel {
                stage('SAST (Semgrep)') {
                    steps {
                        sh 'semgrep --config p/java --config p/owasp-top-ten --error --severity ERROR .'
                    }
                }
                stage('SCA & IaC (Trivy)') {
                    steps {
                        sh 'trivy fs --scanners vuln,misconfig --severity HIGH,CRITICAL --exit-code 1 .'
                    }
                }
            }
        }

        stage('3. Build & Test') {
            steps {
                sh './mvnw clean verify -B'
            }
        }

        stage('4. Build, Scan & Sign Container') {
            steps {
                sh 'docker build -t "$IMAGE_REPO:$IMAGE_TAG" .'
                sh 'trivy image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 "$IMAGE_REPO:$IMAGE_TAG"'
                sh 'syft "$IMAGE_REPO:$IMAGE_TAG" -o cyclonedx-json > sbom.json'
                withCredentials([usernamePassword(credentialsId: 'registry-push-cred', usernameVariable: 'REG_USER', passwordVariable: 'REG_PASS')]) {
                    sh '''
                        echo "$REG_PASS" | docker login registry.company.internal -u "$REG_USER" --password-stdin
                        docker push "$IMAGE_REPO:$IMAGE_TAG"
                    '''
                }
            }
        }

        stage('5. DAST (Staging)') {
            when { branch 'main' }
            steps {
                sh 'zap-baseline.py -t https://staging.company.internal -r zap-report.html -I'
            }
        }
    }

    post {
        always {
            archiveArtifacts artifacts: 'sbom.json, zap-report.html', allowEmptyArchive: true
            cleanWs() // Bersihkan workspace setelah build selesai
        }
    }
}
```

---

## 4. Golang — Membaca Kode & Secure Code Review (Nice-to-Have sampai Wajib)

Banyak microservice berkinerja tinggi, API Gateway, operator Kubernetes, dan security tooling modern ditulis dengan **Golang**. Target kompetensi pada level ini adalah **lancar membaca struktur kode Go**, memahami *idiom* dan *middleware* HTTP-nya, serta mampu **mengidentifikasi celah keamanan saat code review** maupun triase hasil SAST/SCA.

### A. Hal Dasar yang Perlu Lancar Dibaca di Kode Go

- Struktur proyek (`cmd/`, `internal/`, `pkg/`, `go.mod`, `go.sum`).
- Pola HTTP handler & middleware (`net/http`, Gin, Echo, Fiber) — di mana autentikasi, otorisasi, validasi input, dan logging dipasang.
- Penanganan error eksplisit (`if err != nil`), penggunaan `context.Context` (timeout/cancellation), serta `goroutine` + `sync.Mutex` / `channel`.

### B. Kerentanan Khas Golang yang Wajib Diwaspadai saat Review

| Kerentanan | Pola Berbahaya (Red Flag) | Pola Aman (Rekomendasi Review) |
| :--- | :--- | :--- |
| **SQL Injection** | `db.Query(fmt.Sprintf("SELECT * FROM users WHERE email='%s'", email))` | Gunakan placeholder parameter: `db.Query("SELECT * FROM users WHERE email = $1", email)` (atau ORM `Where("email = ?", email)`). |
| **Command Injection** | `exec.Command("sh", "-c", "ls "+userInput)` | Hindari shell; panggil binary langsung dengan argumen terpisah + validasi ketat (`exec.Command("ls", safeArg)`). |
| **Path Traversal** | `os.ReadFile(filepath.Join(baseDir, req.Filename))` tanpa cek `../` | Bersihkan path (`filepath.Clean`) dan verifikasi `strings.HasPrefix(absPath, baseAbsDir+string(os.PathSeparator))`. |
| **SSRF (Cloud Metadata)** | `http.Get(userURL)` tanpa validasi IP hasil DNS resolve dan tanpa batas redirect | Buat custom `http.Client` dengan `DialContext` yang memblokir CIDR privat/link-local (`169.254.169.254` AWS, `100.100.100.200` Alibaba Cloud) dan batasi `CheckRedirect`. |
| **TLS & Crypto Lemah** | `tls.Config{InsecureSkipVerify: true}`, `math/rand` untuk token/OTP, `md5`/`sha1` untuk password | Wajib verifikasi sertifikat TLS (`MinVersion: tls.VersionTLS12`), gunakan `crypto/rand` untuk token, dan `bcrypt`/`argon2id` untuk password. |
| **Missing HTTP Timeout / DoS** | Memakai `http.DefaultClient` (tidak punya timeout) atau `io.ReadAll(r.Body)` tanpa batas ukuran | Selalu set `Timeout` di `http.Client` & `http.Server` (`ReadHeaderTimeout`, `IdleTimeout`) serta batasi body dengan `http.MaxBytesReader`. |
| **Race Condition** | Akses/update `map` atau saldo transaksi dari banyak goroutine tanpa lock | Lindungi shared state dengan `sync.Mutex`/atomic atau transaksi DB, dan jalankan `go test -race ./...` di CI. |
| **Ignored Error & Secret Log** | `_ = authCheck()` atau `log.Printf("req: %+v", req)` yang mencetak field password/token | Jangan abaikan error keamanan; redact field sensitif pada struct logger. |

### C. Security Tooling Wajib untuk Go di CI/CD

```bash
# 1. Static security analyzer khusus Go (mendeteksi SQLi, weak TLS, hardcoded cred, dll.)
gosec ./...

# 2. Cek kerentanan resmi berbasis call-graph (lebih minim false positive dibanding SCA biasa)
govulncheck ./...

# 3. Deteksi race condition pada unit test
go test -race ./...
```

---

## 5. Cloud (Alibaba Cloud / AWS) — IAM, Network, & Secrets (Wajib)

Di lingkungan enterprise/regional Asia Tenggara, kombinasi **AWS** dan **Alibaba Cloud** sangat umum ditemui. Penguasaan **wajib** difokuskan pada tiga pilar keamanan fondasional: **IAM**, **Network**, dan **Secrets**, ditambah pemahaman mekanisme audit untuk verifikasi.

### A. Pemetaan Layanan Keamanan: AWS vs Alibaba Cloud

| Domain | AWS | Alibaba Cloud |
| :--- | :--- | :--- |
| **Identity & Access** | **IAM**, **STS**, **IAM Identity Center** | **RAM** (*Resource Access Management*), **STS**, **CloudSSO** |
| **Multi-Account Guardrail** | **AWS Organizations** + **SCP** | **Resource Directory** + **Control Policy** |
| **Workload Identity (K8s)** | **IRSA** / **EKS Pod Identity** | **RRSA** (*RAM Roles for Service Accounts* di ACK) |
| **Network & Segmentation** | **VPC**, Subnets, Route Tables, **Security Group**, **NACL**, **NAT Gateway** | **VPC**, **vSwitch**, Route Tables, **Security Group**, **Network ACL**, **NAT Gateway** |
| **Edge & Private Access** | **AWS WAF**, **ALB/NLB**, **AWS PrivateLink** / **VPC Endpoints** | **Alibaba Cloud WAF**, **ALB/SLB**, **PrivateLink** |
| **Secrets & Encryption** | **AWS Secrets Manager**, **SSM Parameter Store**, **AWS KMS** | **Alibaba Cloud KMS** (*Secrets Manager* terintegrasi di KMS) |
| **Audit & Threat Detection** | **CloudTrail**, **VPC Flow Logs**, **GuardDuty**, **Security Hub** | **ActionTrail**, **VPC Flow Logs**, **Security Center** (*Cloud Security Center*) |

### B. Pilar 1 — IAM / RAM Hardening (Wajib)

1. **Zero Root Usage & MFA Wajib**:
   - Kunci akun *Root* (AWS) / *Alibaba Cloud Account (Main Account)*: jangan buat Access Key untuk Root, aktifkan **MFA** wajib bagi Root dan seluruh human user.
2. **No Long-Lived Access Keys (Gunakan Role & STS)**:
   - Untuk aplikasi di VM: tempelkan **IAM Instance Profile** (AWS EC2) atau **Instance RAM Role** (Alibaba Cloud ECS).
   - Untuk Kubernetes: gunakan **IRSA / Pod Identity** (EKS) atau **RRSA** (ACK).
   - Untuk CI/CD (Jenkins/GitHub Actions): gunakan **OIDC Federation / AssumeRole (STS)** dengan kredensial berumur pendek (*short-lived token*), bukan AccessKey statis.
3. **Least Privilege & Separation of Duties**:
   - Tolak policy wildcard `Action: "*"` dan `Resource: "*"` pada workload produksi.
   - Pisahkan lingkungan `dev`, `staging`, dan `prod` menggunakan akun berbeda (**AWS Organizations + SCP** atau **Alibaba Cloud Resource Directory + Control Policy**).
4. **Audit Kredensial Rutin**:
   - Audit Access Key yang tidak dipakai > 90 hari, cek *IAM Access Analyzer* (AWS) atau *RAM Credential Report* (Alibaba Cloud), dan aktifkan alert `CloudTrail` / `ActionTrail` untuk perubahan policy sensitif.

### C. Pilar 2 — Network Security (Wajib)

1. **Segmentasi 3-Tier VPC (Public / Private App / Isolated Data)**:
   - Hanya Load Balancer / NAT Gateway / Bastion yang berada di **Public Subnet/vSwitch**.
   - Aplikasi (EC2/ECS, EKS/ACK worker node) wajib di **Private Subnet/vSwitch**.
   - Database (RDS, PolarDB, Redis) wajib di **Isolated Subnet** tanpa Public IP dan hanya menerima koneksi dari Security Group aplikasi pada port spesifik.
2. **Security Group & NACL Hardening**:
   - Dilarang membuka port administratif (`22/SSH`, `3389/RDP`, `3306/MySQL`, `5432/PostgreSQL`, `6379/Redis`, `9200/Elasticsearch`) ke `0.0.0.0/0`.
   - Akses operasional server dilakukan lewat **AWS Systems Manager (SSM) Session Manager** atau **Alibaba Cloud Bastionhost / Cloud Assistant** (tanpa membuka port 22 ke internet).
   - Batasi juga **egress (outbound)** untuk workload sensitif agar mencegah eksfiltrasi data atau reverse shell.
3. **Hardening Metadata Service (Anti-SSRF Escalation!)**:
   - **AWS**: Wajib aktifkan **IMDSv2** (`HttpTokens = required`) pada semua EC2 agar serangan SSRF sederhana tidak bisa mencuri token IAM Role dari `http://169.254.169.254/latest/meta-data/`.
   - **Alibaba Cloud**: Wajib aktifkan **ECS Instance Metadata Security Hardening Mode** (mewajibkan token `X-aliyun-ecs-metadata-token`) untuk melindungi endpoint `http://100.100.100.200/latest/meta-data/`.
4. **Edge Protection & Private Connectivity**:
   - Lindungi endpoint publik dengan **WAF** (OWASP CRS + Rate Limiting) dan pastikan Origin/ALB tidak bisa di-bypass langsung tanpa melewati WAF.
   - Gunakan **VPC Endpoint / PrivateLink** untuk akses ke Object Storage (S3/OSS), Container Registry (ECR/ACR), dan KMS agar trafik tetap di backbone internal cloud.
   - Aktifkan **VPC Flow Logs** untuk investigasi & deteksi anomali jaringan.

### D. Pilar 3 — Secrets & Encryption Management (Wajib)

1. **Zero Hardcoded Secrets**:
   - Dilarang menyimpan password DB, API key, JWT secret, atau private key di Git, Dockerfile, `application.yml`, maupun Terraform `.tfvars` yang ter-commit.
2. **Centralized Secret Vault & Dynamic Injection**:
   - Simpan secret di **AWS Secrets Manager / SSM Parameter Store (SecureString)** atau **Alibaba Cloud KMS Secrets Manager**.
   - Di Kubernetes (EKS/ACK), gunakan **External Secrets Operator (ESO)** atau **Secrets Store CSI Driver** untuk menyinkronkan secret ke Pod secara aman tanpa menyimpan plaintext di repo GitOps.
3. **Rotasi & Enkripsi KMS**:
   - Aktifkan **rotasi otomatis** untuk kredensial database (RDS/PolarDB) dan API token kritikal.
   - Gunakan **Customer Managed Key (CMK)** di AWS KMS / Alibaba Cloud KMS dengan kebijakan akses ketat (pisahkan hak *Key Admin* dan *Key User*) untuk enkripsi disk (EBS/ESSD), storage (S3/OSS), database, dan backup.
   - Pastikan seluruh akses pembacaan secret tercatat di **CloudTrail** / **ActionTrail** dan dimonitor jika terjadi akses anomali di luar jam/identitas wajar.

---

## 6. Checklist Kesiapan & Evaluasi Level Kompetensi

Gunakan tabel berikut untuk menilai kesiapan teknis (self-assessment atau kisi-kisi seleksi/interview):

| Skill | Indikator "Siap Pakai (Target Minimal)" | Indikator "Level Senior / Lead" |
| :--- | :--- | :--- |
| **Java / Spring** | Mampu membaca `SecurityFilterChain`, menemukan SQLi/IDOR/CORS/Actuator exposure saat PR review, dan memberi saran fix yang akurat. | Mampu mendesain standar autentikasi/otorisasi lintas microservice (OAuth2/OIDC/mTLS), membuat custom Semgrep rule internal, dan membimbing developer memperbaiki arsitektur keamanan. |
| **Jenkins / CI-CD** | Mampu melakukan hardening dasar Jenkins (controller executor 0, RBAC, credentials binding, HTTPS) dan menulis `Jenkinsfile` dengan Gitleaks + SAST + Trivy + DAST gate. | Mampu membangun *Shared Library* DevSecOps lintas puluhan repo, ephemeral K8s agents, artifact signing (Cosign + SBOM), serta policy-as-code otomatis tanpa menghambat kecepatan rilis tim. |
| **Golang** | Lancar membaca struktur kode Go, memahami middleware & error handling, menemukan celah umum (SQLi, SSRF, `InsecureSkipVerify`, command injection), serta memvalidasi output `gosec`/`govulncheck`. | Mampu me-review concurrency/race condition keamanan, custom HTTP transport anti-SSRF, dan menulis *security tooling*/automation CLI sendiri menggunakan Go. |
| **Cloud (Alibaba / AWS)** | Mampu merancang/mengaudit IAM/RAM least-privilege (pakai Role/STS), segmentasi VPC/SG + IMDS hardening, dan migrasi hardcoded secrets ke Secrets Manager/KMS di AWS & Alibaba Cloud. | Mampu merancang arsitektur keamanan multi-account (Organizations/Resource Directory + SCP/Control Policy), otomatisasi IaC compliance (Terraform + Checkov/Trivy), dan auto-remediation insiden cloud (SecOps/SOAR). |

---

> **Referensi Terkait di Repositori Ini**:
> - [Panduan Lengkap DevSecOps & SecOps Multi-Cloud](devsecops-secops-cloud-guide.md)
> - [Keamanan Terraform & VA Check (DevSecOps IaC)](../iac/terraform-security-va-guide.md)
> - [Arsitektur & Topologi Keamanan Kubernetes](../containers-k8s/k8s-security-architecture-topology.md)
