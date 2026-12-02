# Panduan & Cheatsheet Lengkap Git Command Line + Use Case Sehari-hari

Referensi praktis **Git CLI** dari operasi harian, branching, stashing, undo/recovery (`reset`, `revert`, `reflog`), strategi branching tim, hingga resep solusi cepat untuk skenario dunia nyata.

---

## Daftar Isi

1. [Konsep 4 Area Kerja Git](#1-konsep-4-area-kerja-git)
2. [Cheatsheet Lengkap Git Command Line](#2-cheatsheet-lengkap-git-command-line)
3. [Use Case & Resep Cepat Skenario Dunia Nyata](#3-use-case--resep-cepat-skenario-dunia-nyata)
4. [Strategi Branching Tim & Conventional Commits](#4-strategi-branching-tim--conventional-commits)
5. [Troubleshooting Masalah Umum Git](#5-troubleshooting-masalah-umum-git)

---

## 1. Konsep 4 Area Kerja Git

Memahami perpindahan file di 4 area ini adalah kunci menguasai Git tanpa pernah takut kehilangan kode:

```text
+-------------------+    git add     +-------------------+   git commit   +-------------------+    git push    +-------------------+
| Working Directory | -------------> |  Staging Area     | -------------> | Local Repository  | -------------> | Remote Repository |
| (File yang diedit)| <------------- |  (Index)          | <------------- | (.git/commits)    | <------------- | (GitHub / GitLab) |
+-------------------+  git restore   +-------------------+   git reset    +-------------------+  git fetch/pull+-------------------+
```

---

## 2. Cheatsheet Lengkap Git Command Line

### 2.1. Setup & Konfigurasi Awal
```bash
git config --global user.name "Nama Anda"
git config --global user.email "anda@company.com"
git config --global init.defaultBranch main
git config --global pull.rebase true                  # Hindari merge commit berantakan saat git pull
git config --global core.autocrlf input               # Standar line-ending LF di Linux/macOS (Windows: true)
git config --list --show-origin                       # Cek seluruh konfigurasi aktif & lokasi filenya
```

### 2.2. Operasi Harian Dasar
```bash
git init                                              # Inisialisasi repo Git baru
git clone <url>                                       # Clone seluruh repo
git clone --depth 1 <url>                             # Shallow clone (hanya commit terakhir — super cepat untuk CI!)
git status -sb                                        # Status ringkas file modified/staged/untracked
git add <file>                                        # Stage 1 file
git add -p                                            # Stage interaktif per potongan baris (patch) — SANGAT RAPI!
git add .                                             # Stage semua perubahan di direktori aktif
git commit -m "feat(vpc): tambah private subnet"      # Commit perubahan yang sudah di-stage
git diff                                              # Lihat perubahan di Working Directory (belum di-stage)
git diff --staged                                     # Lihat perubahan yang sudah di-stage (siap commit)
git log --oneline --graph --decorate --all -n 20      # Riwayat commit visual ringkas 20 terakhir
git show <commit-hash>                                # Lihat detail diff dari 1 commit spesifik
```

### 2.3. Branching, Merging, Rebasing, & Cherry-Pick
```bash
git branch -a                                         # Daftar semua branch lokal & remote
git switch -c feat/login                              # Buat & pindah ke branch baru (modern pengganti checkout -b)
git switch main                                       # Pindah ke branch existing
git branch -d feat/login                              # Hapus branch lokal yang sudah di-merge
git branch -D feat/login                              # Paksa hapus branch lokal (belum di-merge)
git merge feat/login                                  # Gabungkan feat/login ke branch aktif saat ini
git merge --no-ff feat/login                          # Merge sambil mempertahankan riwayat merge commit
git rebase main                                       # Pindahkan commit branch aktif ke atas commit terbaru `main`
git cherry-pick <commit-hash>                         # Ambil 1 commit spesifik dari branch lain ke branch aktif
```

### 2.4. Remote & Kolaborasi
```bash
git remote -v                                         # Lihat URL remote (origin)
git fetch --all --prune                               # Ambil update metadata remote & bersihkan branch remote terhapus
git pull                                              # Fetch + merge/rebase perubahan dari remote
git push -u origin feat/login                         # Push branch baru & set upstream tracking
git push --force-with-lease                           # Force push AMAN (gagal jika ada orang lain baru push — JANGAN pakai --force!)
git push origin --delete feat/login                   # Hapus branch di remote
```

### 2.5. Stash & Worktree (Pindah Tugas Tanpa Commit Setengah Jadi)
```bash
git stash push -m "wip: refactor iam"                 # Simpan sementara perubahan belum di-commit
git stash push -u -m "wip + untracked files"          # Ikut simpan file untracked baru
git stash list                                        # Daftar semua stash
git stash pop                                         # Terapkan stash terakhir & hapus dari daftar
git stash apply stash@{1}                             # Terapkan stash tertentu tanpa menghapusnya

# Git Worktree: buka 2 branch berbeda di 2 folder bersamaan (tanpa bolak-balik stash!)
git worktree add ../repo-hotfix hotfix/urgent
git worktree list
git worktree remove ../repo-hotfix
```

### 2.6. Undo, Reset, Revert, Reflog, & Debugging
```bash
# Batalkan perubahan di Working Directory (belum di-stage)
git restore <file>

# Keluarkan file dari Staging Area (tanpa menghapus isi editan!)
git restore --staged <file>

# Perbedaan 3 mode `git reset` (HANYA untuk commit lokal yang BELUM di-push ke shared branch!)
git reset --soft HEAD~1   # Batalkan commit terakhir; perubahan tetap di STAGING AREA
git reset --mixed HEAD~1  # (Default) Batalkan commit; perubahan kembali ke WORKING DIRECTORY
git reset --hard HEAD~1   # BAHAYA: Batalkan commit & HAPUS perubahan di working directory!

# Cara AMAN membatalkan commit yang SUDAH di-push ke branch bersama (main):
git revert <commit-hash>  # Membuat commit baru yang membalikkan perubahan tanpa menulis ulang history!

# Penyelamat nyawa: melihat riwayat perpindahan HEAD bahkan setelah reset --hard / hapus branch!
git reflog

# Cari tahu siapa yang menulis baris tertentu & di commit mana
git blame -L 10,30 main.tf

# Binary search otomatis untuk mencari commit penyebab bug!
git bisect start
git bisect bad              # Commit sekarang rusak
git bisect good v1.2.0      # Tag/commit lama ini masih sehat
# (Uji tiap commit yang dipilih Git lalu ketik `git bisect good` / `git bisect bad` sampai ketemu!)
git bisect reset            # Selesai & kembali ke HEAD semula
```

### 2.7. Tagging & Versioning
```bash
git tag -a v1.2.0 -m "Release v1.2.0: tambah OIDC"    # Buat annotated tag (disarankan untuk release)
git push origin v1.2.0                                # Push 1 tag ke remote
git push origin --tags                                # Push semua tag
git tag -d v1.2.0 && git push origin :refs/tags/v1.2.0 # Hapus tag lokal & remote
```

---

## 3. Use Case & Resep Cepat Skenario Dunia Nyata

### Use Case 1: Tidak Sengaja Commit ke `main`, Ingin Pindahkan ke Branch Fitur Baru
```bash
# 1. Buat branch baru di posisi commit sekarang (jangan pindah dulu)
git branch feat/my-feature
# 2. Mundurkan `main` ke posisi remote `origin/main`
git reset --hard origin/main
# 3. Pindah ke branch fitur — semua commit Anda aman di sini!
git switch feat/my-feature
```

### Use Case 2: Typo di Pesan Commit Terakhir atau Lupa Menambah 1 File
```bash
git add file-yang-tertinggal.tf
git commit --amend -m "fix(iam): perbaiki policy S3 read-only"
# Jika sudah terlanjur di-push ke branch PR pribadi:
git push --force-with-lease
```

### Use Case 3: Merapikan (Squash) 5 Commit Berantakan Sebelum Open Pull Request
```bash
# Gabungkan 5 commit terakhir menjadi 1 commit rapi secara interaktif
git rebase -i HEAD~5
# Di editor: biarkan baris ke-1 sebagai `pick`, ubah baris ke-2 s/d ke-5 menjadi `squash` (atau `s`)
# Simpan -> tulis 1 pesan commit bersih -> push dengan `git push --force-with-lease`
```

### Use Case 4: Menyelamatkan Branch atau Commit yang Tidak Sengaja Terhapus (`reset --hard` / `branch -D`)
```bash
# 1. Cari hash commit terakhir sebelum terhapus di reflog
git reflog
# Contoh output: a1b2c3d HEAD@{2}: commit: feat: tambah module vpc

# 2. Buat kembali branch di hash tersebut!
git switch -c recovered-branch a1b2c3d
```

### Use Case 5: Sinkronkan Branch Fitur dengan Perubahan Terbaru di `main` + Selesaikan Merge Conflict
```bash
git fetch origin
git rebase origin/main
# Jika muncul CONFLICT:
# 1. Buka file yang konflik (cari tanda <<<<<<<, =======, >>>>>>>), pilih/gabungkan kode yang benar
# 2. Tandai selesai:
git add <file-yang-sudah-diperbaiki>
git rebase --continue
# (Atau batalkan total jika bingung: `git rebase --abort`)
```

### Use Case 6: Mengeluarkan File Secret (misal `terraform.tfvars`) yang Tidak Sengaja Ter-Commit ke Git
> **PERINGATAN**: Jika secret sudah di-push ke remote, **SEGERA REVOKE / ROTASI SECRET TERSEBUT** terlebih dahulu! Menghapus dari Git history tidak membatalkan secret yang sudah sempat dibaca/di-clone.
```bash
# Tambahkan ke .gitignore dan hapus dari tracking Git (tetap ada di laptop lokal):
echo "terraform.tfvars" >> .gitignore
git rm --cached terraform.tfvars
git commit -m "chore: stop tracking terraform.tfvars"

# Untuk membersihkan total dari seluruh history commit (gunakan tool modern `git-filter-repo`):
git filter-repo --path terraform.tfvars --invert-paths
```

---

## 4. Strategi Branching Tim & Conventional Commits

### Perbandingan Strategi Branching

| Strategi | Alur Branch | Paling Cocok Untuk |
| :--- | :--- | :--- |
| **GitHub Flow** | `main` (selalu siap deploy) + branch pendek `feat/*`, `fix/*` → PR → merge ke `main` | Mayoritas tim Web, SaaS, Microservices, dan proyek IaC/Terraform |
| **Trunk-Based Development** | Commit/PR sangat kecil langsung ke `main` setiap hari (didukung **Feature Flags** & CI ketat) | Tim DevOps/SRE matang dengan Continuous Delivery / Deployment |
| **GitFlow** | `main` + `develop` + `feature/*` + `release/*` + `hotfix/*` | Software berversi rilis terjadwal (mobile app, on-prem enterprise binary) |

### Standar Pesan Commit (*Conventional Commits*)
Format: `<type>(<scope>): <deskripsi singkat>`
- `feat(network): tambah private subnet AZ-2` — fitur baru
- `fix(iam): perbaiki ARN bucket pada policy S3` — perbaikan bug
- `chore(deps): upgrade provider aws ke 5.82` — pemeliharaan / dependency
- `docs(readme): tambah panduan deploy prod` — dokumentasi
- `refactor(modules): pisah security group rules` — perubahan struktur kode tanpa ubah perilaku
- `ci(github): tambah trivy IaC VA scan pada PR` — perubahan pipeline CI/CD

---

## 5. Troubleshooting Masalah Umum Git

- **`error: failed to push some refs` (non-fast-forward)**: Remote punya commit baru yang belum ada di lokal Anda → jalankan `git pull --rebase` lalu `git push`.
- **`You are in 'detached HEAD' state`**: Anda checkout langsung ke commit hash atau tag, bukan branch. Jika sudah membuat commit dan ingin menyimpannya: `git switch -c branch-penyelamat`.
- **Line endings berubah di semua file (CRLF vs LF)**: Atur `git config --global core.autocrlf input` dan tambahkan file `.gitattributes` (`* text=auto eol=lf`).
- **Push ditolak karena file > 100 MB (GitHub limit)**: Hapus file besar dari history commit dengan `git filter-repo` (atau gunakan **Git LFS** jika memang aset binary).
