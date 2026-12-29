# Threat model: Cota
<!-- threat-model-format: 1 -->

## System
App Android (Flutter) de controle financeiro manual, de uma pessoa ou de uma família no mesmo aparelho.
Os dados ficam só no aparelho (SQLite em `lib/data/banco.dart`), sem servidor nem conta. A única rede é o
`Atualizador`, que lê `latest.json` e baixa o APK do repo público `cota`. O APK sai do workflow
`Android release` (`.github/workflows/android-release.yml`). Não vão no APK: `test/`, `docs/`, `.github/`.
Instalado fora da Play Store, por arquivo (assumed).

## Principals
- P1 Outro app no mesmo aparelho: sem permissões especiais. Controls: intents para componentes exportados,
  arquivos que coloca em pastas compartilhadas. Trusted for: nothing.
- P2 Rede e hospedagem do GitHub: Controls: as respostas a `latest.json` e ao download do APK (assumed: um
  atacante na rede não quebra TLS; quem controla o `cota` é o dono). Trusted for: nothing além do TLS.
- P3 Autor de um arquivo de backup (`.finbackup`) ou de planilha importada: alguém que manda um arquivo ao
  usuário. Controls: os bytes do arquivo escolhido em Restaurar ou Importar. Trusted for: nothing.
- P4 Pessoa com o celular desbloqueado nas mãos, sem o PIN do app. Controls: a tela, o seletor de apps
  recentes, os gestos. Trusted for: nothing dentro do app.
- P5 Membro da família com o PIN: Controls: tudo no app. Trusted for: ver e mudar todos os dados (assumed:
  o app não separa membros por permissão).
- P6 Dono do repositório e do workflow: Controls: código, chave de assinatura, secrets. Trusted for: tudo.

## Assets
- A1 Dados financeiros no SQLite: receitas, gastos, metas; quem lê sabe a vida financeira da família.
- A2 Senha do backup e PIN (no cofre do aparelho, `flutter_secure_storage`): abrem os backups e o app.
- A3 Arquivos de backup na pasta escolhida: cópia completa de A1, cifrada.
- A4 Integridade do app instalado: um APK falso no lugar da atualização lê A1 e A2.
- A5 Chave de assinatura (secrets do Actions e o Mac do dono) e escrita no repo: quem tem os dois publica uma
  atualização que o app aceita.

## Wanted
- W1 Uma atualização aceita sem ser o APK do Cota assinado com a mesma chave, ou vinda de fora do
  `cota`. Where: S1. Why: dá código no lugar do app (A4) (assumed).
- W2 Um `.finbackup` ou planilha maliciosa que, ao restaurar ou importar, grava dados fora do esperado,
  trava o app sem volta ou apaga dados sem o usuário pedir. Where: S2, S3. Why: P3 só precisa mandar um arquivo (assumed).
- W3 Backup legível sem a senha, ou senha/PIN fáceis de achar por força bruta no arquivo. Where: S2, S5. Why: A3 sai do aparelho (assumed).
- W4 Ler ou mudar dados do app sem o PIN: tela do app nos recentes, componente exportado, arquivo legível
  por outro app, backup do Android. Where: S4, S5. Why: P1 e P4 (assumed).
- W5 Dados do usuário saindo do aparelho por qualquer caminho além do Atualizador. Where: S1, S6. Why: promessa do app (assumed).

## Not wanted
(vazio no primeiro rascunho: o dono preenche com o que já decidiu não tratar)

## Validation
- V1 Um achado nomeia o arquivo ou a resposta de rede que o atacante controla, o caminho no código até o
  efeito e o controle que falta (arquivo e símbolo).
- V2 Achado de parser (planilha, backup, manifesto) mostra a entrada e por que o limite ou a checagem não para ela.
- V3 Checagens locais: `flutter analyze` e `flutter test` (testes em `test/`).

## Surfaces
### S1 Atualizador
- paths: `lib/app/atualizador.dart`, `lib/domain/atualizacao.dart`, `lib/app/mais/tela_atualizacao.dart`, `android/app/src/main/kotlin/com/thalissonbarbosa/cota/MainActivity.kt`, `android/app/src/main/res/xml/atualizacao.xml`
- reached by: P2
- input: o JSON de `latest.json` e os bytes do APK
- invariants:
  - I1 O link do APK é `https://github.com/thalissonbarbosas/cota/releases/download/...apk`. Enforced: `lib/domain/atualizacao.dart` `Manifesto.deJson`.
  - I2 O APK baixado tem o sha256 do manifesto e um tamanho máximo. Enforced: `lib/app/atualizador.dart` `gravarConferindo`.
  - I3 Antes de instalar, o APK é do mesmo pacote, da versão do manifesto e com as mesmas assinaturas. Enforced: `MainActivity.kt` `eDoCota`.
- sinks: abrir o instalador do Android com o arquivo

### S2 Backup e restauração
- paths: `lib/data/backup.dart`, `lib/app/mais/fluxo_backup.dart`, `lib/app/mais/backup_diario.dart`, `lib/domain/backup_diario.dart`, `lib/app/pasta_de_backup.dart`, `android/app/src/main/kotlin/com/thalissonbarbosa/cota/PastaDeBackup.kt`
- reached by: P3, P1 (arquivos na pasta escolhida)
- input: os bytes do `.finbackup` e a senha digitada
- invariants:
  - I4 O backup é cifrado com AES-GCM e chave PBKDF2-HMAC-SHA256 da senha. Enforced: `lib/data/backup.dart` `_cifrar`, `_chave`.
  - I5 Restaurar confere o conteúdo antes de trocar os dados, numa transação: pesos de divisão até 100%, meses de 1 a 12. Enforced: `lib/data/backup.dart` `restaurarBackup`, `_conferir`; `lib/domain/modelos.dart` `Competencia.daChave`.
  - I15 Backup e planilha acima de 64 MiB não são lidos. Enforced: `lib/app/arquivos.dart` `escolher`; `lib/data/backup.dart` `_decifrar`.
  - I16 A limpeza do backup automático só apaga arquivos que o próprio Cota gravou. Enforced: `lib/app/estado.dart` `_fazerBackupDiario` (`backup.gravados`).
- sinks: troca de todo o banco; escrita de arquivos na pasta escolhida

### S3 Importar planilha
- paths: `lib/data/planilha.dart`, `lib/data/importador.dart`, `lib/data/conversao_importacao.dart`, `lib/app/comeco/tela_comeco.dart`
- reached by: P3
- input: um arquivo `.xlsx` (zip com XML) escolhido no primeiro uso
- invariants:
  - I6 Planilha fora do formato vira `PlanilhaInvalida`, sem gravar nada. Enforced: `lib/data/planilha.dart` `lerPlanilha`.
- sinks: descompactar (`archive`), ler XML (`xml`), gravar itens no banco

### S4 Superfície Android
- paths: `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/res/xml/sem_copia.xml`, `android/app/build.gradle.kts`
- reached by: P1, P4
- input: intents, o backup do sistema, a tela de recentes
- invariants:
  - I7 Sem backup do Android para a nuvem ou outro aparelho. Enforced: `AndroidManifest.xml` `allowBackup="false"`, `sem_copia.xml`.
  - I8 O FileProvider não é exportado. Enforced: `AndroidManifest.xml` `provider exported="false"`.
  - I9 Sem print da tela nos recentes: no Android 13+ só nos recentes, antes com `FLAG_SECURE`. Enforced: `MainActivity.kt` `onCreate`.
- sinks: componentes exportados

### S5 PIN e biometria
- paths: `lib/app/seguranca/**`, `lib/app/comeco/tela_primeiro_pin.dart`
- reached by: P4
- input: tentativas de PIN, biometria do aparelho
- invariants:
  - I10 O PIN é guardado como derivação PBKDF2 (50.000 iterações), não em texto. Enforced: `lib/app/seguranca/cadeado.dart` `Cadeado`.
  - I11 Depois de 5 erros, espera crescente entre tentativas, contada no relógio do sistema (`elapsedRealtime`, que mudar a hora não mexe e conta o tempo dormindo); depois de religar, recomeça cheia. Enforced: `lib/app/seguranca/cadeado.dart` `espera`; `MainActivity.kt` canal `cota/relogio`.
  - I14 Volta ao app depois de 1 minuto fora pede o PIN, medido no `elapsedRealtime`, ou depois de religar; o app fica escondido enquanto confere. Enforced: `lib/app/seguranca/cadeado.dart` `voltou`; `lib/app/seguranca/portao.dart`.
- sinks: liberar o app

### S6 Exportar CSV e compartilhar
- paths: `lib/data/exportar_csv.dart`, `lib/app/arquivos.dart`
- reached by: P5
- input: os dados do próprio usuário
- invariants:
  - I12 O CSV só sai quando o usuário pede, pelo compartilhar do Android. Enforced: `lib/app/mais/tela_mais.dart` `_csv`.
- sinks: arquivo compartilhado com outro app

### S7 Publicação
- paths: `.github/workflows/android-release.yml`, `.github/scripts/*.sh`, `android/gradle/wrapper/gradle-wrapper.properties`
- reached by: P6
- input: tags `alpha-*`, `beta-*` e `teste-*`
- invariants:
  - I13 Só tag gera APK; nada roda em push ou PR. Enforced: `.github/workflows/android-release.yml` `on`.
  - I17 A distribuição do Gradle baixada no build tem sha256 fixo. Enforced: `android/gradle/wrapper/gradle-wrapper.properties` `distributionSha256Sum`.
- sinks: publicar no `cota`

## Global invariants
- G1 Nenhuma chamada de rede além do Atualizador. Enforced: `lib/app/atualizador.dart` (único uso de `HttpClient`).
