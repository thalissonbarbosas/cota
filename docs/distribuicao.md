# Distribuição: flavors `direto` e `play`

| | `direto` | `play` |
|---|---|---|
| Para quê | APK fora da loja (cota) | Google Play |
| Atualizador (lê `latest.json`, baixa e instala APK) | sim | não: sem tela, sem aviso, sem chamada |
| `INTERNET` | sim | não (o app não usa rede) |
| `REQUEST_INSTALL_PACKAGES` e FileProvider | sim | não |
| Canal Kotlin `cota/atualizacao` | registrado | não registrado (`BuildConfig.COM_ATUALIZADOR`) |
| Assinatura | chave fixa, para atualizar por cima | chave de envio da Play |

O que é só do `direto` fica em `android/app/src/direto/` (manifesto e `res/xml/atualizacao.xml`); o manifesto principal não tem nada de rede nem de instalação. No Dart, `AppEstado.comAtualizador` vale `appFlavor != 'play'`.

## Compilar

```
# APK direto (o que o workflow Android release faz)
flutter build apk --release --flavor direto --split-per-abi
# -> build/app/outputs/flutter-apk/app-arm64-v8a-direto-release.apk

# Play (bundle)
flutter build appbundle --release --flavor play --build-number=<N> --build-name=<versão>
# -> build/app/outputs/bundle/playRelease/app-play-release.aab

# Rodar em desenvolvimento
flutter run --flavor direto   # ou --flavor play
```

No bundle o versionCode é o próprio `--build-number` (sem o 2000 + do APK por ABI); a Play exige um maior a cada envio.

## Assinatura

Os dois leem `android/key.properties` (fora do git): `storeFile`, `storePassword` e `keyAlias`. O workflow **Play Store** (`gh workflow run play.yml -f build=<N> -f versao=<X.Y.Z>`) monta esse arquivo com os secrets `PLAY_KEYSTORE_*` e guarda o `.aab` como artefato.

O app da Play e o APK direto têm chaves diferentes: um não atualiza o outro. Para trocar, a pessoa faz backup, desinstala e restaura.

## Falta para publicar

- Conta de desenvolvedor e, em conta pessoal nova, teste fechado com 12 pessoas por 14 dias.
- Ficha da loja: ícone 512x512, imagem 1024x500, capturas e descrições.
- Política de privacidade: `docs/privacidade.md`, com link público.
- Formulários: classificação de conteúdo, segurança dos dados (nada coletado) e app financeiro (sem empréstimos).
- Preço: um app publicado grátis não pode virar pago depois.
