# Cota

Controle financeiro à mão (sem IA, sem conectar contas). Flutter, Android primeiro, dados só no aparelho (SQLite).

- Design: Blocos de cor em tons suaves, cantos leves (6 px nos controles, 8 nos cartões), sombras suaves e gradientes nas metas, planos e cartões (desligáveis por item e no app todo, `degradeGeral`); cartão de banco conhecido usa as cores do banco (`lib/app/cartoes/bancos.dart`), a não ser que o usuário escolha outra cor (`Cartao.corDoBanco`). A fonte é `lib/app/tema.dart`.
- Regras de cálculo com exemplos: `docs/regras-de-calculo.md`

## Fatos do repositório

- App id: `com.thalissonbarbosa.cota`, nome "Cota", desenvolvedor ThShiro.
- Base: `main`. Branches `feature/<slug>`, `bugfix/<slug>`, `fix/<slug>` ou `chore/<slug>`, um PR por assunto, merge squash só com o go do Thalisson.
- Commits convencionais, sem `Co-Authored-By`.
- Checagens locais: `flutter analyze` e `flutter test`.
- E2E: Maestro no emulador Android, rodado no Mac, fora do Actions.
- Flavors Android: `direto` (APK fora da loja, com Atualizador, `INTERNET` e `REQUEST_INSTALL_PACKAGES`, em `android/app/src/direto/`) e `play` (bundle da Google Play, sem nada disso; `AppEstado.comAtualizador` é falso). Todo build passa `--flavor`. Detalhes em `docs/distribuicao.md`.
- APK: `flutter build apk --release --flavor direto --split-per-abi`, arquivo `app-arm64-v8a-direto-release.apk`. O versionCode do arm64 é 2000 + build-number; manter esse formato para o APK seguinte instalar por cima.
- Release: workflow `Android release`. A tag `alpha-<N>` (build N, versão `0.N.0-alpha`) ou `beta-<N>` (build 1000+N, versão `1.0.0-beta.N`) num commit da `main` gera o APK arm64 e o release com as notas de `docs/notas/<tag>.md`, que precisam existir antes da tag, com `SHA256SUMS` e `latest.json` (assinado com a chave dos secrets `ANDROID_KEYSTORE_BASE64` e `ANDROID_KEYSTORE_PASSWORD`; sem ela, ou com outro certificado, a tag falha). Antes de instalar, o app confere o sha256 e, no Android, que o APK é do mesmo pacote, da versão do manifesto e assinado com a mesma chave; a tag `teste-<algo>` (qualquer branch, para verificar um PR) ou rodar à mão só gera o artefato. Nunca adicionar gatilho em push ou PR.
- Backup automático: um por dia ao abrir o app, numa pasta que o usuário escolhe (canal `cota/pasta`, `PastaDeBackup.kt`, acesso guardado pelo Android), criptografado com a senha guardada no cofre do aparelho; ficam os 7 mais novos `cota-auto-*.finbackup`. Pasta, senha e data do último ficam no cofre, fora do banco, para restaurar não mudar o destino.
- A pasta `android/` fica no repo: `FlutterFragmentActivity` e `USE_BIOMETRIC` (biometria), sem backup na nuvem, assinatura de release por `android/key.properties` (fora do git; sem ele, usa a chave de debug local). A chave é fixa para o APK atualizar por cima e nunca entra no repo.

## Regras do domínio

- Dinheiro sempre em centavos inteiros (`Centavos`), formatado em pt-BR.
- Cálculos ficam em `lib/domain/` sem UI e sem banco; testes em `test/domain/` com valores esperados vindos da planilha ou feitos à mão, nunca calculados pelo código.
- Nada de rede, com uma exceção: o `Atualizador` (`lib/app/atualizador.dart`) lê o `latest.json` do último release deste repo e baixa o APK de lá, conferindo o sha256. Nada do usuário sai do aparelho, e a checagem automática se desliga em Mais. Nenhuma outra chamada externa.

## Testes e boas práticas

- `flutter analyze` e `flutter test` passam antes de cada commit; o CI manual (`gh workflow run ci.yml --ref <branch>`) roda os mesmos dois.
- Toda regra nova ou corrigida em `lib/domain/` ganha teste em `test/domain/`; bug corrigido começa por um teste que falha.
- Mudança de dados ganha teste em `test/data/` com migração do banco antigo; mudança de tela ou de cor ganha caso em `test/app/visual_test.dart`.
- Cores só por `lib/app/tema.dart`; a lima do app é `lima`, e o ícone usa o mesmo verde-limão.
- Sem comentários no código: o nome e uma função menor carregam o sentido; o motivo vai na descrição do PR.
- Um PR por assunto, commits convencionais de um assunto cada, merge squash só com o go do Thalisson.
