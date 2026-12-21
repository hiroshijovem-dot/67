# Blocoverso Launcher: arquitetura

Launcher separado do jogo, em português (BR). Sem login, sem contas, sem multijogador dentro dele.

## Tecnologia

- Godot 4.3 (mesmo motor do jogo), projeto próprio em `launcher/`.
- Exporta para Windows e Linux, como o jogo.
- Não depende de servidor próprio: a lista de versões vem de um endereço configurado pelo usuário.

## Pastas no PC

Raiz padrão: `Blocoverso` dentro da pasta do usuário (`%USERPROFILE%\Blocoverso` no Windows, `~/Blocoverso` no Linux). Pode ser trocada em Configurações.

```
Blocoverso/
  Launcher/          configuração (config.json), lista em cache (lista.json), downloads temporários
  Versions/<versao>/ uma pasta por versão instalada, com o executável do jogo
  Saves/             mundos. Compartilhados por todas as versões compatíveis. Nunca apagados ao atualizar
  Screenshots/       capturas (reservado)
  Settings/          ajustes (reservado; hoje o jogo guarda os ajustes no próprio PC)
```

## Lista de versões (JSON)

O usuário configura o endereço da lista em Configurações. O launcher não traz endereço embutido.

```json
{
  "novidades": [
    {"titulo": "Blocoverso 0.5", "data": "2026-12-20", "texto": "Inventário novo, drops de animais e sons."}
  ],
  "versoes": [
    {
      "versao": "0.5",
      "nome": "Blocoverso 0.5",
      "url": "https://ENDERECO-DO-ARQUIVO/Blocoverso-0.5-windows.zip",
      "sha256": "64 caracteres hexadecimais do arquivo .zip",
      "exe": "Blocoverso.exe",
      "formato_saves": 2,
      "tamanho": 31457280
    }
  ]
}
```

- `versao`: nome da pasta em `Versions/`. Só letras, números, `.`, `_` e `-`.
- `url`: arquivo `.zip` (só ZIP; o launcher não abre tar.gz).
- `sha256`: obrigatório. Arquivo que não bate é descartado.
- `formato_saves`: versão do formato dos saves que esta versão entende.
- `exe`: executável dentro da pasta da versão. Padrão: `Blocoverso.exe` no Windows, `Blocoverso.x86_64` no Linux.

A última cópia da lista fica em `Launcher/lista.json`, para o launcher abrir sem internet.

## Fluxo de instalação

1. Baixa o `.zip` para `Launcher/downloads/<versao>.zip.part`, com progresso.
2. Até 3 tentativas, com espera crescente, se a rede falhar.
3. Confere o sha256. Se não bater, apaga o arquivo e tenta de novo.
4. Extrai em `Versions/<versao>.tmp` (recusa caminhos com `..` ou absolutos).
5. Troca o nome para `Versions/<versao>` e só então considera a versão instalada.

Atualizar é instalar a nova versão ao lado da antiga. Excluir apaga só `Versions/<versao>`.

## Saves compartilhados

- Ao jogar, o launcher abre o jogo com `--pasta-saves="<raiz>/Saves"`.
- O jogo usa essa pasta no lugar de `user://mundos` quando recebe o argumento. Sem argumento, funciona como antes.
- `Saves/formato.json` guarda a maior versão de formato de save já usada. Uma versão com `formato_saves` menor que isso não abre os saves (o launcher avisa e bloqueia).

## Telas

Jogar · Instalações · Novidades · Configurações · Pasta do jogo · Sobre.

## Fora desta etapa

- Assinatura de código e atualização do próprio launcher.
- Arquivos tar.gz.
- Pasta de capturas (a tela de capturas ainda não existe no jogo).
