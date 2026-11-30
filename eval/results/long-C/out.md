# Rust로 만드는 CLI 도구 개발 실무 핸드북

## Rust로 CLI를 만드는 이유와 프로젝트 시작

명령줄 도구는 한번 배포하면 여러 사람의 셸, CI 스크립트, cron 작업 안에서 오래 돌아갑니다. 그래서 도구를 어떤 언어로 만들지는 "내가 쓰기 편한가"보다 "사용자 환경에서 얼마나 손이 덜 가는가"로 정하는 편이 낫습니다. 이 장에서는 Rust가 이 기준에서 어떤 이점과 비용을 주는지 정리하고, 핸드북 전체가 이어 쓸 예제 `logsift` 프로젝트의 뼈대를 만듭니다.

### Rust를 고를 만한 이유

첫째, 결과물이 단일 바이너리입니다. Python이나 Node.js 도구는 사용자 쪽에 맞는 버전의 인터프리터와 의존성 패키지가 있어야 하지만, Rust 바이너리는 실행 파일 하나만 복사하면 됩니다. 이 점은 Go와 비슷한 경험입니다. 둘째, 인터프리터를 띄우는 단계가 없어 시작이 빠릅니다. 셸 파이프라인 안에서 수백 번 호출되는 도구라면 이 차이가 체감됩니다. 셋째, 소유권 규칙 덕분에 해제된 메모리 접근이나 데이터 경쟁 같은 오류를 컴파일 시점에 막습니다. 가비지 컬렉터 없이 이 보장을 얻는다는 점이 Go와 갈리는 지점입니다. 넷째, 생태계가 CLI 쪽으로 잘 갖춰져 있습니다. 인자 파싱의 clap, 오류 처리의 thiserror와 anyhow, 테스트의 assert_cmd와 insta처럼 장마다 쓸 크레이트가 이미 널리 쓰이고 있습니다.

### 감수해야 할 비용

비용도 분명합니다. 컴파일이 느려서 의존성이 늘수록 빌드와 CI 시간이 길어집니다. 학습 곡선도 가파릅니다. 소유권과 빌림, `Result` 기반 오류 처리, 트레이트를 이해하기 전까지는 컴파일러와 씨름하는 시간이 깁니다. 몇 줄짜리 일회성 스크립트나 팀 안에서만 잠깐 쓰는 자동화라면 셸이나 Python이 더 빠른 선택입니다. 반대로 여러 사람에게 배포하고, 큰 입력을 다루고, 몇 년 유지할 도구라면 이 비용을 감수할 만합니다. 우리가 만들 `logsift`는 후자에 속합니다.

### 예제 도구 logsift

`logsift`는 로그 파일 또는 표준 입력(stdin)을 읽어 패턴으로 걸러 내고 집계해 출력하는 도구입니다. 하위 명령(subcommand)은 세 가지입니다.

- `logsift search <PATTERN> [PATHS...]`: 패턴과 일치하는 줄을 출력합니다.
- `logsift stats [PATHS...]`: 로그를 집계해 요약을 보여 줍니다.
- `logsift self-update`: 새 버전을 내려받아 자신을 교체합니다.

프로젝트는 `cargo new`로 시작하고, 라이브러리 진입 파일을 직접 추가합니다.

```sh
cargo new logsift
cd logsift
touch src/lib.rs
```

`src/main.rs`와 `src/lib.rs`가 함께 있으면 Cargo는 같은 이름의 바이너리 크레이트와 라이브러리 크레이트를 한 패키지 안에 만듭니다. 최종 디렉터리 구조와 각 파일을 채울 장은 다음과 같습니다.

```text
logsift/
├── Cargo.toml
├── src/
│   ├── main.rs    # 얇은 진입점 (이 장)
│   ├── lib.rs     # 모듈 선언과 run 함수 (이 장)
│   ├── cli.rs     # clap 정의 (2장)
│   ├── config.rs  # logsift.toml 읽기와 병합 (2장)
│   ├── error.rs   # LogsiftError (3장)
│   ├── search.rs  # search 하위 명령 로직 (4~5장)
│   └── stats.rs   # stats 하위 명령 로직 (4~5장)
└── tests/         # 통합 테스트 (7장)
```

### main.rs는 얇게, 로직은 lib.rs에

로직을 `lib.rs` 쪽에 두는 이유는 테스트와 재사용입니다. 라이브러리 함수는 단위 테스트에서 바로 호출할 수 있고, 다른 프로그램이 `logsift`를 의존성으로 가져다 쓸 수도 있습니다. `main.rs`는 라이브러리를 부르고 결과를 프로세스 종료로 바꾸는 일만 맡습니다.

```rust
// src/main.rs
fn main() {
    if let Err(err) = logsift::run() {
        eprintln!("logsift: {err}");
        std::process::exit(1);
    }
}
```

```rust
// src/lib.rs
pub fn run() -> Result<(), Box<dyn std::error::Error>> {
    // 2장 이후로 인자 파싱과 하위 명령 실행을 채웁니다.
    Ok(())
}
```

여기서 쓴 `Box<dyn Error>`와 고정된 종료 코드 1은 임시 자리입니다. 3장에서 `LogsiftError`와 anyhow, 종료 코드 규약으로 바꿉니다.

### Cargo.toml 기본 항목

`[package]`에는 crates.io 게시와 배포 도구가 읽는 메타데이터를 처음부터 채워 둡니다.

```toml
[package]
name = "logsift"
version = "0.1.0"
edition = "2024"   # cargo new가 넣는 값을 그대로 둡니다 (확인 필요)
description = "Filter and summarize log files from the command line"
license = "MIT OR Apache-2.0"
repository = "https://github.com/example/logsift"
readme = "README.md"

[dependencies]
# 2장부터 clap = { version = "4", features = ["derive"] } 같은 항목을 추가합니다.
```

`name`은 바이너리 이름이 되므로 사용자가 셸에 입력할 이름과 맞춥니다. 최소 지원 Rust 버전을 적는 `rust-version` 필드는 13장의 MSRV 정책에서 다룹니다.

#### 흔한 실수

- 모든 로직을 `main.rs`에 몰아넣습니다. 나중에 테스트를 붙이려면 결국 `lib.rs`로 옮겨야 하므로 처음부터 나눕니다.
- 패키지 이름과 사용자가 입력할 명령 이름이 다릅니다. 이름을 바꿔야 한다면 `[[bin]]` 섹션으로 바이너리 이름을 명시합니다.
- `cargo build`나 `cargo run`의 debug 빌드 결과로 속도를 판단합니다. 성능은 `--release` 빌드로 보고, 프로파일 설정은 10장과 11장에서 다룹니다.
- `description`, `license`, `repository`를 비워 둡니다. 게시나 배포 단계에서 뒤늦게 채우게 되므로 프로젝트를 만들 때 적어 둡니다.

뼈대가 섰으니 다음 장에서는 clap으로 `logsift`의 하위 명령과 옵션을 선언하고 `logsift.toml` 설정 파일을 읽어 합칩니다.

## 인자 파싱(clap)과 설정 파일

앞 장에서 비워 둔 `src/cli.rs`와 `src/config.rs`를 이 장에서 채웁니다. Python의 argparse나 Go의 flag 패키지는 파서 객체에 인자를 하나씩 등록하고 결과를 사전이나 포인터로 받습니다. clap의 derive API는 구조체와 열거형에 derive 매크로를 붙여서 인자 정의와 파싱 결과 타입을 하나로 묶습니다. 파싱이 끝나면 컴파일러가 타입을 아는 값이 손에 들어오므로, 문자열 키로 값을 꺼내다 오타를 내는 일이 없습니다.

### 의존성과 명령줄 정의

```toml
[dependencies]
clap = { version = "4", features = ["derive", "env"] }
serde = { version = "1", features = ["derive"] }
toml = "0.8"          # 버전 확인 필요
directories = "5"     # 버전 확인 필요
```

`env` 피처를 켜야 인자에 `env` 속성을 붙일 수 있습니다. 최상위 `Cli`는 `Parser`, 하위 명령(subcommand) 열거형은 `Subcommand`로 derive합니다. 문서 주석(`///`)은 그대로 `--help` 설명이 됩니다.

```rust
use clap::{Args, Parser, Subcommand};
use std::path::PathBuf;

/// 로그를 패턴으로 걸러 내고 집계합니다.
#[derive(Parser)]
#[command(version, about)]
pub struct Cli {
    /// 설정 파일 경로
    #[arg(long, global = true, env = "LOGSIFT_CONFIG")]
    pub config: Option<PathBuf>,

    #[command(subcommand)]
    pub command: Command,
}

#[derive(Subcommand)]
pub enum Command {
    /// 패턴과 일치하는 줄을 찾습니다.
    Search {
        pattern: String,
        paths: Vec<PathBuf>,
        #[command(flatten)]
        opts: CommonOpts,
    },
    /// 로그를 집계합니다.
    Stats {
        paths: Vec<PathBuf>,
        #[command(flatten)]
        opts: CommonOpts,
    },
    /// 새 버전으로 바꿉니다.
    SelfUpdate,
}

#[derive(Args)]
pub struct CommonOpts {
    /// 출력할 최대 결과 수
    #[arg(long, env = "LOGSIFT_MAX_RESULTS")]
    pub max_results: Option<usize>,
}
```

clap은 변형 이름 `SelfUpdate`를 `self-update`로 바꿔 하위 명령 이름으로 씁니다. 여러 하위 명령에 같은 옵션이 필요하면 `CommonOpts`처럼 `Args` 구조체로 묶어 `flatten`하고, 모든 하위 명령에 통하는 옵션은 `--config`처럼 `global = true`를 줍니다. `paths`는 `Vec<PathBuf>`로 받는 데서 멈춥니다. 비어 있거나 `-`일 때 표준 입력(stdin)을 읽는 처리는 4장에서 다룹니다.

환경 변수와 명령줄 인자의 우선순위는 clap이 정리해 줍니다. 같은 값을 둘 다 주면 인자가 이깁니다. 설정 파일은 clap이 모르는 계층이므로 우리가 그 아래에 직접 끼워 넣어야 합니다.

### "지정 안 함"과 "기본값"을 구별하기

`max_results`에 `default_value = "100"`을 박아 두면 문제가 생깁니다. 사용자가 아무것도 주지 않아도 값이 100으로 채워지므로, 이 100이 사용자가 고른 값인지 기본값인지 알 수 없습니다. 그러면 `logsift.toml`에 적은 값이 늘 덮입니다. 그래서 병합 대상 필드는 명령줄 쪽에서 `Option<T>`로 받고, 기본값은 병합 마지막 단계에서 채웁니다.

### 설정 파일 읽기와 위치

```rust
use directories::ProjectDirs;
use serde::Deserialize;
use std::{fs, io::ErrorKind, path::{Path, PathBuf}};

#[derive(Debug, Default, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct FileConfig {
    pub max_results: Option<usize>,
}

pub fn default_path() -> Option<PathBuf> {
    ProjectDirs::from("", "", "logsift")
        .map(|d| d.config_dir().join("logsift.toml"))
}

// 오류 타입은 3장에서 LogsiftError로 정리합니다.
pub fn load(explicit: Option<&Path>) -> anyhow::Result<FileConfig> {
    let path = match explicit.map(Path::to_path_buf).or_else(default_path) {
        Some(p) => p,
        None => return Ok(FileConfig::default()),
    };
    match fs::read_to_string(&path) {
        Ok(text) => Ok(toml::from_str(&text)?),
        // 기본 위치에 파일이 없으면 오류가 아닙니다.
        Err(e) if e.kind() == ErrorKind::NotFound && explicit.is_none() => {
            Ok(FileConfig::default())
        }
        Err(e) => Err(e.into()),
    }
}
```

`ProjectDirs`는 운영체제마다 다른 설정 디렉터리를 돌려줍니다. Linux는 XDG 규약을 따르고 macOS와 Windows는 각자의 관례 경로를 씁니다. 정확한 경로 모양은 플랫폼 문서로 확인해야 합니다. `--config`나 `LOGSIFT_CONFIG`로 경로를 명시했는데 파일이 없으면 오류로 보고, 기본 위치에 파일이 없으면 기본값으로 진행합니다.

`#[serde(default)]`는 파일에 빠진 키를 `Default` 값으로 채웁니다. `deny_unknown_fields`는 `max_result`처럼 오타 난 키를 파싱 오류로 잡아 줍니다. 대신 새 버전에서 추가한 키를 담은 설정 파일을 예전 바이너리가 읽으면 실패합니다. 사용자가 여러 버전을 섞어 쓸 일이 많다면 이 속성을 빼고 모르는 키는 무시하는 편이 낫습니다.

### 계층 병합

```rust
pub struct Config {
    pub max_results: usize,
}

const DEFAULT_MAX_RESULTS: usize = 100;

pub fn merge(cli: &CommonOpts, file: &FileConfig) -> Config {
    Config {
        max_results: cli.max_results          // 인자 또는 환경 변수
            .or(file.max_results)             // 설정 파일
            .unwrap_or(DEFAULT_MAX_RESULTS),  // 기본값
    }
}
```

`Option::or`를 위 계층부터 이어 붙이면 우선순위가 코드 모양 그대로 드러납니다. 필드가 늘어도 한 줄씩 같은 패턴으로 추가하면 됩니다. figment나 config 같은 크레이트가 이런 계층 병합을 대신해 주기도 합니다. 이 핸드북은 원리를 보이려고 직접 병합합니다. 병합이 끝난 `Config`는 모든 값이 확정된 타입이라 나머지 코드가 `Option`을 신경 쓸 필요가 없습니다.

#### 흔한 실수

- 병합 대상 인자에 `default_value`를 줘서 설정 파일 값이 영영 적용되지 않습니다.
- `env` 피처를 켜지 않고 `env` 속성을 써서 컴파일 오류를 만납니다.
- 기본 위치에 설정 파일이 없을 때 오류로 종료해, 처음 설치한 사용자가 바로 실패를 봅니다.
- 경로를 `String`으로 받아 비 UTF-8 경로를 다루지 못합니다. `PathBuf`로 받습니다(자세한 내용은 4장).
- 하위 명령마다 같은 옵션을 복사해 붙입니다. `flatten`이나 `global = true`로 한곳에 모읍니다.

설정 파일 파싱 실패나 잘못된 인자를 어떤 오류 타입으로 표현하고 어떤 종료 코드로 끝낼지는 다음 장에서 정합니다.

## 오류 처리(thiserror, anyhow)와 종료 코드

설정 파일을 읽다가 실패하거나 사용자가 잘못된 정규식을 넘겼을 때 logsift가 무엇을 출력하고 어떤 종료 코드로 끝날지 이 장에서 정합니다. Rust에는 예외가 없고 실패를 `Result<T, E>` 값으로 돌려주기 때문에, 오류 타입을 어떻게 설계하느냐가 곧 사용자가 보는 메시지와 종료 코드를 결정합니다.

### 라이브러리는 thiserror, 바이너리는 anyhow

logsift는 오류를 두 층으로 나눕니다. `src/lib.rs` 쪽 코드는 호출자가 "패턴이 잘못됐는지, 파일을 못 읽었는지"를 `match`로 구분할 수 있어야 하므로, thiserror로 `LogsiftError` 열거형을 정의합니다. 반면 `src/main.rs`는 오류를 사람이 읽을 메시지로 바꿔 보여 주기만 하면 되므로 anyhow의 `anyhow::Error` 하나로 모든 오류를 받고, 실패 지점마다 문맥을 덧붙입니다.

`?` 연산자는 Go의 `if err != nil { return err }`를 한 글자로 줄인 것과 비슷합니다. 다른 점은 반환할 때 `From` 트레이트로 오류 타입을 자동 변환한다는 것입니다. Python 예외처럼 호출 스택을 몰래 거슬러 올라가지 않고, 함수 시그니처에 실패 가능성이 드러납니다.

```toml
[dependencies]
thiserror = "1"  # 버전 확인 필요
anyhow = "1"     # 버전 확인 필요
```

```rust
// src/error.rs
use std::path::PathBuf;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum LogsiftError {
    #[error("cannot read {}", .path.display())]
    Io {
        path: PathBuf,
        #[source]
        source: std::io::Error,
    },
    #[error("invalid pattern `{pattern}`")]
    Pattern {
        pattern: String,
        #[source]
        source: regex::Error,
    },
    #[error("invalid config file {}", .path.display())]
    Config {
        path: PathBuf,
        #[source]
        source: toml::de::Error,
    },
}
```

`#[error("...")]`가 `Display` 구현이 되고, `#[source]`는 원인 오류를 사슬로 연결합니다. 경로 정보가 필요 없는 변형이라면 `#[from] std::io::Error`를 붙여 `?`만으로 변환되게 해도 됩니다. 다만 경로가 빠진 "No such file or directory"는 사용자에게 쓸모가 적어서, logsift는 경로를 담는 쪽을 택했습니다.

바이너리에서는 anyhow의 `Context` 트레이트로 문맥을 붙입니다. `.context("...")`는 고정 문자열에, `.with_context(|| format!(...))`는 실패할 때만 문자열을 만들어야 할 때 씁니다. 출력할 때 `{:#}`는 원인 사슬을 한 줄로 잇고, `{:?}`는 원인을 여러 줄로 나열합니다(정확한 출력 모양은 확인 필요).

### panic과 Result의 구분

기준은 단순합니다. 사용자 입력, 파일, 네트워크처럼 예상할 수 있는 실패는 `Result`로 돌려줍니다. "여기 도달하면 우리 코드에 버그가 있다"는 불변식 위반만 panic으로 처리합니다. `unwrap`과 `expect`는 테스트 코드, 또는 왜 절대 실패하지 않는지 `expect` 메시지로 설명할 수 있는 곳에서만 씁니다.

### main에서 종료 코드로 바꾸기

`fn main() -> anyhow::Result<()>`도 동작하지만 실패하면 종료 코드가 하나로 고정되어 경우별로 고를 수 없습니다. logsift는 `main`이 `std::process::ExitCode`를 반환하게 하고, 실제 일은 `run()`에 맡깁니다. 종료 코드 규약은 0 성공, 1 일치 없음 또는 일반 오류, 2 사용법 오류로, grep 계열 도구의 관례와 비슷합니다(세부 관례는 확인 필요).

여기서 중요한 설계는 "일치 없음"을 오류로 보지 않는 것입니다. 검색 결과가 없는 것은 정상 결과의 한 종류이므로 `run()`이 값으로 돌려줍니다.

```rust
// src/main.rs
use std::process::ExitCode;
use anyhow::Context;
use clap::Parser;
use logsift::{cli::Cli, LogsiftError, Outcome};

fn main() -> ExitCode {
    match run() {
        Ok(Outcome::Matched) => ExitCode::SUCCESS,
        Ok(Outcome::NoMatch) => ExitCode::from(1),
        Err(err) => {
            eprintln!("logsift: error: {err:#}");
            ExitCode::from(exit_code_for(&err))
        }
    }
}

fn exit_code_for(err: &anyhow::Error) -> u8 {
    match err.downcast_ref::<LogsiftError>() {
        Some(LogsiftError::Pattern { .. }) => 2,
        _ => 1,
    }
}

fn run() -> anyhow::Result<Outcome> {
    let cli = Cli::parse();
    let config = logsift::config::load(&cli)
        .context("failed to load configuration")?;
    logsift::execute(&cli, &config)
}
```

`downcast_ref::<LogsiftError>()`는 `context`로 감싼 오류 안에서도 원래 타입을 꺼냅니다. 잘못된 정규식은 사용자가 고쳐야 할 입력이므로 2로 분류했습니다. 인자 형식 자체가 틀리면 `Cli::parse()`가 도움말과 함께 스스로 프로세스를 끝내는데, clap은 이때 사용법 오류용 종료 코드를 씁니다(값은 확인 필요). 그 값이 우리 규약의 2와 같은지 확인해 두면 규약이 한 곳에서 어긋나지 않습니다. 오류 메시지는 반드시 `eprintln!`으로 stderr에 내보내서 파이프로 이어진 다음 명령이 오류 문장을 데이터로 받지 않게 합니다.

#### 흔한 실수

- 라이브러리 함수가 `anyhow::Result`를 반환해 호출자가 오류 종류를 `match`로 구분하지 못합니다.
- 문맥 없이 `?`만 이어 써서 사용자는 어떤 파일인지 모르는 "No such file or directory"만 보게 됩니다.
- 깊은 함수에서 `std::process::exit`를 호출합니다. 소멸자가 실행되지 않아 `BufWriter`에 남은 출력이 flush되지 않고 사라집니다.
- 오류 메시지를 `println!`으로 stdout에 찍어 출력 데이터와 섞습니다.
- 귀찮아서 `unwrap`을 남발해 사용자 입력 실수가 panic 메시지와 함께 끝납니다.

오류를 로그로 남기는 법과 `RUST_BACKTRACE`는 6장에서, 테스트에서 종료 코드를 검증하는 법은 7장에서 다룹니다. 다음 장에서는 이 오류 구조 위에서 파일과 표준 입출력을 읽고 쓰는 실제 코드를 만듭니다.

## 파일과 표준 입출력 다루기

오류를 종료 코드로 바꾸는 틀이 섰으니, 이제 logsift가 실제로 입력을 읽고 결과를 내보내는 경로를 정합니다. CLI는 파이프 중간에 끼어 쓰이는 일이 많아서 입출력 처리 방식이 사용감과 속도를 대부분 결정합니다.

### 파일과 stdin을 하나로 묶기

유닉스 도구는 경로 인자가 없거나 `-`이면 stdin을 읽습니다. Python의 `fileinput`과 같은 관례입니다. s02에서 `PATHS`를 `Vec<PathBuf>`로 받았으므로 비어 있으면 `-` 하나로 채우고, 각 경로를 `Box<dyn BufRead>`로 엽니다. 이렇게 하면 `src/search.rs`와 `src/stats.rs`는 입력이 파일인지 파이프인지 모릅니다.

줄 단위 읽기에는 `BufReader`를 씁니다. `lines()`는 편하지만 줄마다 `String`을 새로 만들고, UTF-8이 아닌 줄을 만나면 오류를 냅니다. 로그에는 깨진 바이트가 섞이기 쉬우므로 `read_until`로 버퍼 하나를 재사용하고 `regex::bytes::Regex`로 바이트를 직접 검사합니다. 사람이 읽을 출력만 필요하면 `String::from_utf8_lossy`로 깨진 부분을 대체 문자로 바꾸는 방법도 있지만, 원본 바이트를 그대로 보존하지는 못합니다.

```rust
// src/search.rs
use regex::bytes::Regex;
use std::fs::File;
use std::io::{self, BufRead, BufReader, Write};
use std::path::Path;

pub fn open_input(path: &Path) -> io::Result<Box<dyn BufRead>> {
    if path.as_os_str() == "-" {
        Ok(Box::new(io::stdin().lock()))
    } else {
        Ok(Box::new(BufReader::new(File::open(path)?)))
    }
}

pub fn search<R: BufRead, W: Write>(re: &Regex, mut input: R, out: &mut W) -> io::Result<u64> {
    let mut buf = Vec::new();
    let mut hits = 0;
    while input.read_until(b'\n', &mut buf)? > 0 {
        if re.is_match(&buf) {
            out.write_all(&buf)?;
            hits += 1;
        }
        buf.clear();
    }
    Ok(hits)
}
```

경로도 마찬가지입니다. 파일 이름이 UTF-8이라는 보장이 없으므로 `PathBuf`/`OsString`으로 다루고, 화면에 찍을 때만 `path.display()`를 씁니다.

### stdout 잠금과 BrokenPipe

`println!`은 호출할 때마다 stdout 잠금을 잡고, Rust의 stdout은 줄 단위로 버퍼링합니다. 일치하는 줄이 많으면 잠금과 시스템 호출이 줄 수만큼 반복됩니다. 그래서 `stdout().lock()`을 `BufWriter`로 감싸 한 번만 잠그고, 끝에서 `flush`를 직접 호출해 쓰기 오류를 받아 냅니다.

`logsift search ERROR app.log | head` 같은 파이프에서는 `head`가 먼저 끝나 파이프가 닫힙니다. Rust 프로그램은 SIGPIPE를 무시하도록 설정된 채 시작하므로 이 상황이 `io::ErrorKind::BrokenPipe` 쓰기 오류로 나타나고, `println!`을 썼다면 panic이 납니다(세부 동작은 확인 필요). 사용자 입장에서는 정상적인 사용이므로 메시지 없이 성공으로 끝내는 것이 맞습니다.

```rust
// src/main.rs 일부
fn is_broken_pipe(err: &anyhow::Error) -> bool {
    err.chain().any(|e| {
        e.downcast_ref::<std::io::Error>()
            .is_some_and(|io| io.kind() == std::io::ErrorKind::BrokenPipe)
    })
}
```

`run()`이 돌려준 오류가 여기에 걸리면 `ExitCode::SUCCESS`를 반환하고, 나머지는 s03의 종료 코드 규약을 그대로 따릅니다.

### 원자적 쓰기와 디렉터리 순회

결과나 설정을 파일에 쓰다가 중간에 끊기면 반쯤 쓴 파일이 남습니다. 대상과 같은 디렉터리에 임시 파일을 만들고, 다 쓴 뒤 `sync_all`을 거쳐 `rename`으로 바꾸면 읽는 쪽은 옛 파일이나 새 파일 중 하나만 봅니다. 같은 디렉터리여야 같은 파일 시스템이 보장되어 `rename`이 성공합니다. `tempfile` 크레이트의 `NamedTempFile::new_in`과 `persist`가 이 과정을 감쌉니다. Windows에서 대상 파일이 이미 있을 때의 동작 차이는 확인 필요입니다.

디렉터리 인자를 받으려면 순회 크레이트를 고릅니다. `walkdir`는 단순 재귀 순회에 심볼릭 링크 따라가기 같은 옵션을 줍니다. `ignore`는 ripgrep이 쓰는 크레이트로 `.gitignore`와 숨김 파일 규칙을 존중합니다. logsift는 프로젝트 폴더 안의 로그를 훑는 용도가 많아 `ignore`의 `WalkBuilder`를 기본으로 두고, 모든 파일을 보고 싶을 때를 위해 규칙을 끄는 옵션을 둡니다.

```toml
[dependencies]
regex = "1"
tempfile = "3"   # 버전 확인 필요
ignore = "0.4"   # 버전 확인 필요
```

#### 흔한 실수

- 루프 안에서 `println!`을 불러 줄마다 잠금과 시스템 호출을 반복합니다.
- `BufWriter`를 `flush` 없이 버립니다. drop 시점의 flush는 오류를 무시하므로 마지막 출력과 쓰기 오류가 함께 사라집니다.
- `BrokenPipe`를 일반 오류처럼 다뤄 `head`와 엮을 때마다 stderr에 오류 메시지를 찍습니다.
- `path.to_str().unwrap()`으로 경로를 문자열로 바꿔 비 UTF-8 파일 이름에서 panic이 납니다.
- 임시 파일을 `/tmp`처럼 다른 파일 시스템에 만들어 `rename`이 실패합니다.

다음 장에서는 이렇게 만든 파일 하나 단위의 검색 함수를 여러 파일에 병렬로 돌리는 방법을 다룹니다.

## 비동기와 병렬 처리(tokio, rayon)

파일 하나를 읽고 검색하는 함수가 갖춰졌으니, 이제 경로 수십 개를 한꺼번에 받았을 때 그 함수를 어떻게 동시에 돌릴지 정합니다. Go는 고루틴과 스케줄러를 언어에 내장했고, Node.js는 이벤트 루프 위에서 돌아갑니다. Python은 asyncio와 multiprocessing 가운데 하나를 고릅니다. Rust는 언어가 `async`/`await` 문법만 제공하고, 그 코드를 실제로 돌리는 런타임과 스레드 풀은 크레이트로 고릅니다. 고를 자유가 있는 만큼 기준을 먼저 세워야 합니다.

### 무엇에 무엇을 쓰는가

기준은 작업이 무엇을 기다리느냐입니다. 여러 로그 파일을 읽어 정규식을 맞추고 집계하는 일은 대부분 CPU를 씁니다. 이런 CPU 바운드 작업에는 데이터 병렬 처리 크레이트인 rayon이 맞습니다. 원격 서버에서 로그를 받아 오거나 새 버전이 있는지 확인하는 일은 대부분 네트워크 응답을 기다립니다. 이런 I/O 바운드 작업에는 비동기 런타임인 tokio가 맞습니다.

동시성이 필요 없는 경우도 많습니다. 로컬 파일 몇 개를 읽는 정도라면 스레드를 나누는 비용이 이득보다 클 수 있으므로 순차 처리로 시작하고, 실제로 느릴 때 병렬화합니다. 느린지 판단하는 측정 방법은 성능을 다루는 장에서 설명합니다.

### rayon으로 여러 파일 검색하기

rayon의 `par_iter`는 일반 반복자의 `iter`를 바꿔 끼우는 것만으로 작업을 스레드 풀에 나눠 줍니다. 핵심은 각 스레드가 stdout에 직접 쓰지 않고 결과를 값으로 돌려준다는 점입니다. 여러 스레드가 동시에 출력하면 줄이 섞이고, 파일 순서도 실행할 때마다 달라집니다. `collect`는 입력 순서를 유지하므로, 결과를 모은 뒤 한곳에서 출력하면 순차 버전과 같은 출력이 나옵니다.

```toml
[dependencies]
rayon = "1"
```

```rust
// src/search.rs
use rayon::prelude::*;
use regex::Regex;
use std::path::PathBuf;

use crate::error::LogsiftError;

pub struct FileMatches {
    pub path: PathBuf,
    pub lines: Vec<String>,
}

pub fn search_files(
    re: &Regex,
    paths: &[PathBuf],
) -> Vec<Result<FileMatches, LogsiftError>> {
    paths
        .par_iter()
        .map(|path| search_file(re, path)) // 앞 장에서 만든 단일 파일 검색 함수
        .collect() // 입력 순서 유지
}
```

`Regex`를 여러 스레드가 참조로 함께 쓸 수 있는 것은 `Regex`가 `Sync`이기 때문입니다. 클로저가 `Rc`나 `RefCell`처럼 스레드 사이에서 안전하지 않은 값을 잡으면 `Send`/`Sync` 제약 때문에 컴파일이 실패합니다. 데이터 경쟁을 실행 중이 아니라 컴파일 시점에 막는다는 점이 Python이나 Go와 다릅니다. 파일별 오류는 `LogsiftError`로 그대로 돌아오므로, 바이너리 쪽에서 오류는 stderr에 알리고 나머지 결과는 출력한 뒤 앞서 정한 종료 코드 규약을 적용합니다.

`stats`처럼 결과를 하나로 합칠 때는 공유 `Mutex<Stats>`에 모든 스레드가 몰려 들어가게 하지 않습니다. 각 스레드가 부분 집계를 만들고 마지막에 합치는 `fold`/`reduce` 패턴을 씁니다. 항목이 `Result`라면 `try_reduce`로 첫 오류에서 멈출 수 있습니다.

```rust
// src/stats.rs
pub fn stats_files(paths: &[PathBuf]) -> Result<Stats, LogsiftError> {
    paths
        .par_iter()
        .map(|path| count_file(path)) // Result<Stats, LogsiftError>
        .try_reduce(Stats::default, |a, b| Ok(a.merge(b)))
}
```

스레드 수는 기본적으로 논리 코어 수를 따릅니다. 사용자가 줄이고 싶을 때를 위해 `-j/--jobs` 옵션을 두고, `main`에서 작업 시작 전에 전역 풀을 한 번 설정합니다. rayon은 `RAYON_NUM_THREADS` 환경 변수도 읽습니다(동작 세부는 확인 필요).

```rust
// src/cli.rs의 search/stats 인자에 추가
#[arg(short = 'j', long)]
pub jobs: Option<usize>,

// src/main.rs
if let Some(n) = args.jobs {
    rayon::ThreadPoolBuilder::new().num_threads(n).build_global()?;
}
```

### tokio 런타임은 필요할 때만

`#[tokio::main]`을 `main`에 붙이면 간단하지만, `search`와 `stats`처럼 네트워크를 쓰지 않는 하위 명령도 매번 런타임을 만들고 tokio에 의존하게 됩니다. logsift에서 비동기가 필요한 곳은 `self-update`와 원격 로그 조회뿐이므로, 그 하위 명령 안에서만 `tokio::runtime::Builder`로 런타임을 만들고 `block_on`으로 비동기 함수를 끝까지 돌립니다. 요청 몇 개를 기다리는 정도면 스레드 하나로 도는 `new_current_thread`로 충분합니다. 여러 요청을 받아 무거운 처리까지 동시에 해야 할 때 `new_multi_thread`를 고릅니다.

```toml
[dependencies]
# 피처 이름 확인 필요
tokio = { version = "1", features = ["rt", "macros", "signal"] }
```

피처는 필요한 것만 켭니다. `full`을 켜면 편하지만 컴파일 시간과 의존성이 늘어납니다.

```rust
// src/main.rs
fn run_self_update() -> anyhow::Result<()> {
    let rt = tokio::runtime::Builder::new_current_thread()
        .enable_all()
        .build()?;
    rt.block_on(async {
        tokio::select! {
            res = check_latest_version() => res, // 구현은 외부 프로세스와 업데이트를 다루는 장에서
            _ = tokio::signal::ctrl_c() => anyhow::bail!("사용자가 중단했습니다"),
        }
    })
}
```

### 두 세계를 섞을 때

비동기 태스크 안에서 큰 파일을 동기로 읽거나 정규식 검색 같은 CPU 작업을 오래 돌리면, 그동안 런타임 스레드가 막혀 다른 태스크가 진행하지 못합니다. 이런 작업은 `tokio::task::spawn_blocking`으로 블로킹 전용 스레드에 넘깁니다. 원격 로그를 받아 온 뒤 검색하는 흐름이라면, 다운로드는 `await`로 기다리고 검색은 `spawn_blocking` 안에서 하며, 그 안에서 rayon의 `par_iter`를 불러도 됩니다.

```rust
let body: Vec<u8> = fetch_remote_log(&url).await?;
let matches = tokio::task::spawn_blocking(move || search_bytes(&re, &body))
    .await??; // 바깥 ?는 JoinError, 안쪽 ?는 검색 오류
```

### Ctrl-C 처리

동기 경로(`search`, `stats`)에서는 `ctrlc` 크레이트로 핸들러를 등록해 `AtomicBool` 플래그만 세우고, 작업 루프가 파일이나 줄 단위로 그 플래그를 확인해 멈추게 합니다. 핸들러 안에서 바로 프로세스를 끝내면 임시 파일 정리나 버퍼 flush를 건너뜁니다.

```rust
use std::sync::{atomic::{AtomicBool, Ordering}, Arc};

let interrupted = Arc::new(AtomicBool::new(false));
let flag = Arc::clone(&interrupted);
ctrlc::set_handler(move || flag.store(true, Ordering::SeqCst))?;

// 작업 루프 안
if interrupted.load(Ordering::SeqCst) {
    return Err(LogsiftError::Interrupted); // 변형 이름은 예시
}
```

비동기 경로에서는 위 예제처럼 `tokio::signal::ctrl_c()`를 `tokio::select!`의 한 갈래로 둡니다. 어느 경로든 정리를 마친 뒤 종료 코드는 오류 처리 장의 규약을 따릅니다. 셸 관례에 맞춰 130 같은 값을 쓸지는 확인 필요입니다.

#### 흔한 실수

- 파일 두세 개에도 `par_iter`를 써서 스레드 준비 비용 때문에 오히려 느려집니다. 입력이 작으면 순차 처리로 둡니다.
- 병렬 클로저 안에서 `println!`으로 바로 출력해 줄이 섞이고 순서가 바뀝니다. 결과를 `collect`한 뒤 한곳에서 씁니다.
- `async fn` 안에서 `std::fs::read`나 무거운 검색을 그대로 호출해 런타임 스레드를 막습니다. `spawn_blocking`으로 넘깁니다.
- 이미 `block_on` 중인 런타임 안에서 다시 런타임을 만들어 `block_on`을 호출하면 panic이 납니다. 런타임 생성은 하위 명령 진입점 한 곳에서만 합니다.
- Ctrl-C 핸들러에서 `std::process::exit`를 불러 정리 없이 종료합니다. 플래그를 세우고 정상 경로로 빠져나옵니다.

병렬로 돌기 시작하면 어느 단계가 얼마나 걸렸는지 눈으로 따라가기 어려워지므로, 다음 장에서는 로깅과 진단 정보를 stderr로 남기는 방법을 다룹니다.

## 로깅과 진단

앞 장에서 병렬 처리와 비동기 런타임을 넣고 나면 "지금 어느 단계에서 시간이 걸리는가", "어떤 파일을 건너뛰었는가"를 사용자가 직접 확인할 방법이 필요해집니다. 이 장은 그 질문에 답하는 로깅과 버그 리포트용 진단 정보를 logsift에 붙입니다.

출발점은 출력 대상의 분리입니다. 사용자가 요청한 결과(일치한 줄, 집계표)는 stdout으로, 로그·경고·진단은 stderr로 보냅니다. 그래야 `logsift search ERROR app.log | sort`나 `logsift stats > report.txt` 같은 파이프와 리디렉션에 로그가 섞이지 않고, 스크립트가 stdout을 그대로 파싱할 수 있습니다. `println!`은 stdout, `eprintln!`은 stderr로 가며, 뒤에서 설정할 로거도 stderr로 쓰도록 명시합니다. Python의 `logging` 기본 핸들러가 stderr로 쓰는 것과 같은 관례입니다.

### log와 tracing 중 무엇을 고를까

Rust 로깅은 크게 두 조합으로 나뉩니다. log 크레이트는 매크로만 제공하는 퍼사드이고 실제 출력은 env_logger 같은 구현이 맡습니다. tracing은 로그 이벤트에 더해 span(시작과 끝이 있는 구간)과 구조화된 필드를 다루며, 출력은 tracing-subscriber가 맡습니다.

| 항목 | log + env_logger | tracing + tracing-subscriber |
| --- | --- | --- |
| 구조화된 필드 | 제한적입니다 | `key = value` 필드를 기본으로 지원합니다 |
| 구간(span)과 소요 시간 | 없습니다 | span이 닫힐 때 시간을 기록합니다 |
| 비동기 문맥 | 태스크 경계를 따라가지 못합니다 | span이 태스크를 따라 이어집니다 |
| 의존성 무게 | 가볍습니다 | 상대적으로 무겁습니다 |

단순한 동기 CLI라면 log 쪽으로 충분합니다. logsift처럼 단계별 시간을 남기고 싶거나 앞 장의 tokio 경로가 있다면 tracing이 낫습니다. 의존 크레이트가 log 매크로로 남긴 레코드를 tracing으로 넘기는 브리지 크레이트도 있습니다(크레이트 이름과 설정 방법은 확인 필요). 이 장은 tracing으로 진행합니다.

```toml
[dependencies]
tracing = "0.1"  # 버전 확인 필요
tracing-subscriber = { version = "0.3", features = ["env-filter"] }  # 버전 확인 필요
```

### -v/-q로 수준 조절하기

s02에서 만든 `Cli` 구조체에 두 필드만 추가합니다. `ArgAction::Count`를 쓰면 `-vv`처럼 반복한 횟수가 숫자로 들어옵니다.

```rust
// src/cli.rs
#[derive(Parser)]
#[command(version, about)]
pub struct Cli {
    /// 로그를 더 자세히 출력합니다 (-v, -vv, -vvv)
    #[arg(short, long, action = clap::ArgAction::Count, global = true)]
    pub verbose: u8,

    /// 경고를 숨기고 오류만 출력합니다
    #[arg(short, long, action = clap::ArgAction::Count, global = true,
          conflicts_with = "verbose")]
    pub quiet: u8,

    #[command(subcommand)]
    pub command: Command,
}
```

기본 수준은 warn이 무난합니다. 정상 실행에서는 stderr가 조용하고, 건너뛴 파일 같은 문제만 보입니다. `-v`는 info, `-vv`는 debug, `-vvv` 이상은 trace, `-q`는 error로 매핑합니다.

`RUST_LOG`와 함께 쓸 때의 우선순위는 설정 우선순위(환경 변수 < 명령줄 인자)에 맞춥니다. `-v`나 `-q`가 주어지면 그것이 이기고, 아무것도 없을 때만 `RUST_LOG`를 읽으며, 둘 다 없으면 warn입니다. `RUST_LOG=logsift=debug`처럼 크레이트(모듈) 단위로 수준을 고르는 필터 문법은 tracing-subscriber의 `EnvFilter`가 해석합니다.

```rust
// src/main.rs
use tracing_subscriber::{fmt::format::FmtSpan, EnvFilter};

fn init_logging(cli: &Cli) {
    let filter = if cli.verbose > 0 || cli.quiet > 0 {
        let level = if cli.quiet > 0 {
            "error"
        } else {
            match cli.verbose {
                1 => "info",
                2 => "debug",
                _ => "trace",
            }
        };
        EnvFilter::new(format!("logsift={level}"))
    } else {
        EnvFilter::try_from_default_env()
            .unwrap_or_else(|_| EnvFilter::new("logsift=warn"))
    };

    tracing_subscriber::fmt()
        .with_env_filter(filter)
        .with_writer(std::io::stderr)
        .with_span_events(FmtSpan::CLOSE)
        .init();
}
```

`init_logging`은 `main`에서 인자 파싱 직후 한 번만 부릅니다. `lib.rs`, `search.rs` 같은 라이브러리 쪽은 `tracing::debug!` 같은 매크로만 쓰고 subscriber를 설치하지 않습니다. 로거를 어떻게 출력할지는 바이너리가 정할 일이고, 라이브러리가 설치하면 다른 프로그램이 logsift를 라이브러리로 쓸 때 충돌합니다. 같은 역할을 해 주는 clap-verbosity-flag 같은 보조 크레이트도 있으니 직접 매핑하기 번거로우면 검토해 볼 만합니다(API 세부는 확인 필요).

### span으로 단계 시간 남기기

위 설정의 `FmtSpan::CLOSE`는 span이 닫힐 때 그 구간의 소요 시간을 함께 출력합니다. 검색과 집계 단계를 span으로 감싸면 `-v` 한 번으로 어느 단계가 느린지 볼 수 있습니다.

```rust
// src/search.rs
use tracing::{debug, info_span, instrument};

#[instrument(skip_all, fields(files = paths.len()))]
pub fn search(pattern: &Regex, paths: &[PathBuf]) -> Result<bool, LogsiftError> {
    let read = info_span!("read");
    let lines = read.in_scope(|| read_all(paths))?;
    debug!(lines = lines.len(), "입력을 읽었습니다");

    let _filter = info_span!("filter").entered();
    // ... 일치 검사와 출력
}
```

`#[instrument]`는 함수 전체를 span으로 만들고, `info_span!`은 함수 안의 일부 구간을 감쌉니다. 출력 형식과 시간 표시 방식은 tracing-subscriber 버전에 따라 다를 수 있습니다(확인 필요). 이것은 가벼운 진단용이며, 벤치마크와 프로파일링은 s11에서 다룹니다. debug 로그에 토큰이나 사용자 정보가 든 경로를 그대로 남기지 않도록 주의합니다. 비밀 값 취급의 상세는 s12에서 다룹니다.

### 백트레이스와 버그 리포트용 정보

`RUST_BACKTRACE=1`을 설정하면 panic이 났을 때 호출 스택을 출력하고, `RUST_BACKTRACE=full`은 생략 없이 전부 보여 줍니다. anyhow 오류도 이 환경 변수가 켜져 있으면 생성 시점의 백트레이스를 담는데, 정확한 조건(Rust 버전, `RUST_LIB_BACKTRACE`와의 관계)은 확인 필요입니다. 사용자에게는 "문제가 생기면 `RUST_BACKTRACE=1`로 다시 실행해 출력을 첨부해 달라"고 안내하면 됩니다.

버그 리포트에는 버전 번호만으로는 부족할 때가 많습니다. 커밋 해시, 빌드 타깃, 켜진 피처를 `--version`에 덧붙이면 재현이 쉬워집니다. clap은 `-V`에 짧은 버전을, `--version`에 `long_version`을 보여 주는 방식을 지원합니다(동작 세부는 확인 필요). 값은 build.rs가 `cargo:rustc-env=LOGSIFT_GIT_HASH=...` 같은 지시로 컴파일 시점 환경 변수를 넣어 주고, 코드는 `env!`로 읽습니다.

```rust
const LONG_VERSION: &str = concat!(
    env!("CARGO_PKG_VERSION"), "\n",
    "commit: ", env!("LOGSIFT_GIT_HASH"), "\n",
    "target: ", env!("LOGSIFT_BUILD_TARGET"),
);

#[derive(Parser)]
#[command(version, long_version = LONG_VERSION, about)]
pub struct Cli { /* ... */ }
```

build.rs와 xtask 구성 자체는 s10에서, 이 정보를 이슈 템플릿으로 수집하는 절차는 s13에서 다룹니다.

#### 흔한 실수

- 진단 메시지를 `println!`으로 찍어 파이프로 넘어가는 결과를 오염시킵니다. 사용자 결과가 아니면 모두 stderr로 보냅니다.
- 라이브러리 코드에서 subscriber나 로거를 초기화합니다. 초기화는 `main` 한 곳에서만 합니다.
- 로거를 초기화하기 전에 로그를 남겨 메시지가 조용히 사라집니다. 설정 파일 읽기처럼 이른 단계의 로그가 필요하면 초기화를 그보다 앞에 둡니다.
- `-v`와 `RUST_LOG` 중 무엇이 이기는지 정하지 않아 사용자가 수준을 바꿔도 반영되지 않는다고 느낍니다. 우선순위를 정하고 `--help`에 적어 둡니다.
- 매 줄을 처리하는 핫 루프 안에서 로그 메시지를 포맷합니다. 필터에 걸러지는 수준이라도 인자 계산 비용이 들 수 있으니 줄 단위 로그는 trace로 낮추거나 집계해서 한 번만 남깁니다.

다음 장은 이렇게 나눈 stdout과 stderr, 그리고 종료 코드가 의도대로 나오는지 테스트로 고정합니다.

## 테스트(단위, 통합, 스냅샷)

앞에서 정한 종료 코드 규약과 stdout/stderr 분리는 테스트로 고정해 두어야 리팩터링 중에도 깨지지 않습니다. 이 장에서는 logsift를 세 겹으로 검증합니다. 함수 단위로 로직을 확인하는 단위 테스트, 바이너리를 실제로 실행해 인자·출력·종료 코드를 보는 통합 테스트, 길고 형식이 중요한 출력을 파일로 고정하는 스냅샷 테스트입니다.

### 단위 테스트: 로직을 lib 쪽에 두는 이유

`main.rs`를 얇게 두고 검색·집계 로직을 `src/search.rs`, `src/stats.rs`에 둔 것은 테스트 때문이기도 합니다. 바이너리를 띄우지 않고 함수를 바로 호출하면 테스트가 빠르고, 실패했을 때 원인을 좁히기도 쉽습니다. Rust는 테스트 모듈을 같은 소스 파일 안에 두는 관례를 따릅니다. Python에서 `tests/test_search.py`를 따로 만드는 것과 달리, 비공개 함수도 `use super::*`로 바로 불러 검증합니다.

```rust
// src/search.rs
pub fn matching_lines<'a>(pattern: &str, input: &'a str) -> Vec<&'a str> {
    input.lines().filter(|line| line.contains(pattern)).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn finds_only_matching_lines() {
        let input = "INFO start\nERROR disk full\nINFO done\n";
        assert_eq!(matching_lines("ERROR", input), vec!["ERROR disk full"]);
    }

    #[test]
    fn parses_config_without_panic() -> Result<(), Box<dyn std::error::Error>> {
        let cfg: crate::config::Config = toml::from_str("")?;
        let _ = cfg;
        Ok(())
    }
}
```

`matching_lines`는 설명용으로 단순화한 함수입니다. 두 번째 테스트처럼 테스트 함수가 `Result`를 반환하게 하면 `unwrap()`을 늘어놓지 않고 `?`를 씁니다. `Err`가 나오면 테스트는 실패로 처리됩니다. `#[cfg(test)]`가 붙은 모듈은 `cargo test`에서만 컴파일되므로 릴리스 바이너리에는 들어가지 않습니다.

### 통합 테스트: 사용자가 보는 것을 검증하기

사용자가 실제로 접하는 것은 함수가 아니라 인자, 출력, 종료 코드입니다. `tests/` 디렉터리의 각 파일은 별도 크레이트로 컴파일되어 라이브러리의 공개 API만 볼 수 있고, 여기서 바이너리를 직접 실행합니다. 필요한 크레이트는 dev-dependencies에 넣습니다.

```toml
[dev-dependencies]
assert_cmd = "2"   # 버전 확인 필요
predicates = "3"   # 버전 확인 필요
assert_fs = "1"
insta = { version = "1", features = ["filters"] }  # 피처 이름 확인 필요
```

assert_cmd는 Cargo가 빌드한 바이너리를 찾아 실행하고, predicates는 출력 내용을 검사하는 조건식을 제공합니다. 테스트 입력 파일은 assert_fs의 `TempDir`로 만듭니다. `TempDir`은 값이 스코프를 벗어나면 디렉터리를 지우므로 테스트끼리 파일을 공유하다 간섭하는 일이 없습니다. 파일 생성 헬퍼가 필요 없다면 tempfile 크레이트의 `TempDir`로도 충분합니다.

```rust
// tests/cli.rs
use assert_cmd::Command;
use assert_fs::prelude::*;
use predicates::prelude::*;

fn logsift(dir: &assert_fs::TempDir) -> Command {
    // 최신 assert_cmd에서 권장 방식이 바뀌었을 수 있음(확인 필요)
    let mut cmd = Command::cargo_bin("logsift").unwrap();
    cmd.current_dir(dir.path())
        .env_remove("LOGSIFT_PATTERN") // 예시 변수 이름
        .env_remove("RUST_LOG");
    cmd
}

#[test]
fn exit_codes_follow_convention() -> Result<(), Box<dyn std::error::Error>> {
    let dir = assert_fs::TempDir::new()?;
    dir.child("app.log").write_str("INFO start\nERROR disk full\n")?;

    logsift(&dir).args(["search", "ERROR", "app.log"])
        .assert()
        .code(0)
        .stdout(predicate::str::contains("disk full"))
        .stderr(predicate::str::is_empty());

    logsift(&dir).args(["search", "WARN", "app.log"])
        .assert()
        .code(1);

    logsift(&dir).args(["search"]) // PATTERN 누락
        .assert()
        .code(2)
        .stderr(predicate::str::contains("Usage"));
    Ok(())
}

#[test]
fn reads_stdin_when_no_path() {
    let dir = assert_fs::TempDir::new().unwrap();
    logsift(&dir).args(["search", "ERROR", "-"])
        .write_stdin("ERROR from pipe\n")
        .assert()
        .success()
        .stdout(predicate::str::contains("from pipe"));
}
```

이 테스트는 세 가지를 한꺼번에 고정합니다. 하나는 일치 있음 0, 일치 없음 1, 사용법 오류 2라는 종료 코드 규약이고, 하나는 정상 실행 때 stderr가 비어 있다는 출력 분리 원칙이며, 마지막은 `-`를 주면 stdin을 읽는 관례입니다. `-v`를 붙였을 때 진단 메시지가 stdout이 아니라 stderr에만 나오는지도 같은 방식으로 확인합니다. clap의 사용법 메시지 문구는 버전에 따라 바뀔 수 있으므로 `"Usage"`처럼 짧은 부분만 검사하는 편이 안전합니다.

`logsift` 헬퍼 함수는 격리를 맡습니다. 개발자 셸에 `LOGSIFT_` 변수가 남아 있거나 홈 디렉터리에 `logsift.toml`이 있으면, 설정 우선순위 때문에 테스트 결과가 사람마다 달라집니다. `.env_remove`로 관련 변수를 지우고 작업 디렉터리를 임시 디렉터리로 옮겨 이를 막습니다. 사용자 설정 파일 경로까지 막으려면 설정 디렉터리를 가리키는 환경 변수(플랫폼마다 다름)를 임시 경로로 덮어쓰거나, 설정 파일 경로를 인자로 받는 옵션을 두는 방법이 있습니다. 테스트 환경에서는 stdout이 TTY가 아니므로 색상 출력이 꺼진 상태로 검사된다는 점도 알아 둡니다.

### 스냅샷 테스트: insta로 출력 형식 고정하기

`logsift stats`처럼 여러 줄짜리 표를 내는 명령은 `contains`로 몇 단어를 확인해서는 형식 변화를 잡지 못합니다. 출력 전체를 기대값으로 코드에 적으면 테스트가 금세 읽기 어려워집니다. insta는 출력 전체를 `tests/snapshots/` 아래 `.snap` 파일로 저장하고, 다음 실행부터 그 파일과 비교합니다.

```rust
#[test]
fn stats_output_snapshot() -> Result<(), Box<dyn std::error::Error>> {
    let dir = assert_fs::TempDir::new()?;
    dir.child("app.log").write_str("INFO a\nERROR b\nINFO c\n")?;

    let output = logsift(&dir).args(["stats", "app.log"]).output()?;
    let stdout = String::from_utf8(output.stdout)?;

    // 실행마다 달라지는 임시 경로를 고정 문자열로 바꿈
    let stdout = stdout.replace(&dir.path().display().to_string(), "[TMP]");
    insta::assert_snapshot!(stdout);
    Ok(())
}
```

처음 실행하면 기준 스냅샷이 없으므로 테스트가 실패하고 `.snap.new` 파일이 생깁니다. 이때 `cargo insta review`를 실행하면 새 출력과 기존 스냅샷의 차이를 보며 항목별로 수락하거나 거부합니다. `cargo insta` 하위 명령은 insta 크레이트와 별개인 cargo-insta 도구를 `cargo install cargo-insta`로 따로 설치해야 쓸 수 있습니다. 수락한 `.snap` 파일은 저장소에 커밋합니다. 그래야 코드 리뷰에서 출력 형식 변화가 diff로 드러납니다. 구조체 전체를 비교하고 싶다면 `assert_debug_snapshot!`을 씁니다.

### 비결정적 요소 정규화

스냅샷이 실행할 때마다 달라지면 테스트는 쓸모가 없어집니다. 흔한 원인은 타임스탬프, 임시 디렉터리 경로, Windows와 Unix의 경로 구분자, 그리고 `HashMap` 순회 순서입니다. 경로는 위 예제처럼 문자열 치환으로 고정하고, 구분자는 `\`를 `/`로 바꿔 통일합니다. 집계 결과는 출력 전에 정렬하거나 `BTreeMap`을 써서 순서를 결정적으로 만듭니다. 이는 테스트만을 위한 조치가 아니라 사용자에게도 안정된 출력을 주는 설계입니다. insta에는 정규식으로 출력의 일부를 치환하는 filters 설정과, 직렬화된 값의 특정 필드를 가리는 redaction 기능이 있습니다. 정확한 사용법과 필요한 피처는 문서에서 확인해야 합니다(확인 필요).

#### 흔한 실수

- 로직을 `main.rs`에 두어 단위 테스트를 쓸 수 없고, 모든 검증을 느린 바이너리 실행에 맡깁니다.
- 개발자 환경의 `LOGSIFT_` 변수나 `logsift.toml`이 테스트에 새어 들어가 내 컴퓨터에서만 통과합니다.
- 스냅샷에 절대 경로나 현재 시각이 그대로 들어가 다른 컴퓨터나 다음 실행에서 깨집니다.
- `cargo insta review`에서 변경 내용을 읽지 않고 전부 수락해 회귀를 기준값으로 굳힙니다.
- stdout 내용만 검사하고 종료 코드는 확인하지 않아, 스크립트가 의존하는 규약이 조용히 바뀝니다.

테스트가 출력이 TTY가 아닐 때의 동작을 고정했다면, 다음 장에서는 출력이 사람의 터미널로 갈 때 색상과 진행 표시를 어떻게 켜고 끄는지 다룹니다.

## 터미널 UI와 색상, 진행 표시

logsift의 결과는 사람이 터미널에서 읽을 때도 있고, `sort`나 `grep` 같은 다른 프로그램이 파이프로 받아 갈 때도 있습니다. 색상과 진행 표시줄은 사람에게만 도움이 되고, 프로그램에는 ANSI 제어 문자라는 잡음이 됩니다. 그래서 이 장에서 다루는 기능은 모두 "출력이 지금 누구에게 가는가"를 판단하는 데서 출발합니다. Python의 colorama나 rich, Node.js의 chalk가 맡던 자리를 Rust에서는 몇 개의 작은 크레이트가 나눠 맡습니다.

### TTY 감지와 색상 결정 순서

예전에는 atty 같은 크레이트로 TTY 여부를 확인했지만, 지금은 표준 라이브러리의 `std::io::IsTerminal` 트레이트로 충분합니다(안정화된 Rust 버전은 확인 필요). stdout과 stderr는 따로 리디렉션될 수 있으므로 각각 검사합니다.

색상을 켤지는 다음 순서로 정합니다. `--color=always`나 `--color=never`가 주어지면 그대로 따릅니다. `auto`(기본값)이면 `NO_COLOR` 환경 변수가 설정되어 있을 때 색상을 끄고, 그렇지 않으면 TTY일 때만 켭니다. NO_COLOR 관례는 값과 상관없이 변수가 설정되어 있는지로 판단합니다(빈 문자열을 어떻게 볼지 같은 세부 규칙은 확인 필요). `--color` 옵션은 s02의 `src/cli.rs`에 필드 하나만 더하면 됩니다.

```rust
use clap::ValueEnum;
use std::io::IsTerminal;

#[derive(Clone, Copy, Debug, ValueEnum)]
pub enum ColorChoice {
    Auto,
    Always,
    Never,
}

// Cli 구조체 안:
// #[arg(long, value_enum, default_value = "auto")]
// pub color: ColorChoice,

pub fn use_color(choice: ColorChoice) -> bool {
    match choice {
        ColorChoice::Always => true,
        ColorChoice::Never => false,
        ColorChoice::Auto => {
            std::env::var_os("NO_COLOR").is_none() && std::io::stdout().is_terminal()
        }
    }
}
```

### 색상 크레이트 고르기

선택지는 크게 둘입니다. anstream은 clap과 같은 계열의 크레이트로, 출력 스트림을 감싸 대상이 터미널이 아니면 ANSI 코드를 자동으로 걷어 내고 Windows 콘솔에 맞게 변환합니다. 판단을 스트림에 맡기고 싶을 때 맞습니다. owo-colors는 문자열에 `.red()`, `.bold()` 같은 메서드를 붙이는 가벼운 크레이트이고, 켜고 끄는 판단은 우리 코드가 직접 합니다. 위의 `use_color`처럼 결정 지점을 한곳에 모아 둔 logsift에는 owo-colors가 단순합니다. 오래된 Windows 콘솔까지 지원해야 한다면 anstream 쪽이 손이 덜 갑니다.

`search`는 일치한 부분만 강조합니다. 색상이 꺼져 있으면 원래 줄을 그대로 씁니다.

```rust
use owo_colors::OwoColorize;
use regex::Regex;
use std::io::Write;

pub fn write_match(out: &mut impl Write, line: &str, re: &Regex, color: bool) -> std::io::Result<()> {
    if !color {
        return writeln!(out, "{line}");
    }
    let mut last = 0;
    for m in re.find_iter(line) {
        write!(out, "{}", &line[last..m.start()])?;
        write!(out, "{}", m.as_str().red().bold())?;
        last = m.end();
    }
    writeln!(out, "{}", &line[last..])
}
```

`out`에는 s04에서 만든 잠금 걸린 `BufWriter`를 그대로 넘기면 됩니다.

### 진행 표시줄은 stderr에

여러 파일을 검색할 때는 indicatif로 전체 진행 상황을 보여 줍니다. 진행 표시줄은 반드시 stderr에 그립니다. stdout에 그리면 `logsift search ERROR *.log > out.txt`의 결과 파일에 갱신 문자가 섞입니다. indicatif의 `ProgressBar`는 기본으로 stderr에 그리며, 여러 스레드에서 공유할 수 있어 s05의 rayon 구조 위에 그대로 얹을 수 있습니다.

```rust
use indicatif::{ProgressBar, ProgressStyle};
use std::io::IsTerminal;

let pb = if quiet || !std::io::stderr().is_terminal() {
    ProgressBar::hidden()
} else {
    let pb = ProgressBar::new(paths.len() as u64);
    pb.set_style(ProgressStyle::with_template("{bar:40} {pos}/{len} {msg}")?);
    pb
};
// 파일 하나를 끝낼 때마다
pb.inc(1);
// 모두 끝나면
pb.finish_and_clear();
```

진행 중에 경고를 stderr에 찍어야 한다면 `pb.println`이나 `pb.suspend`를 거쳐 표시줄이 잠시 비켜서게 합니다. 그냥 `eprintln!`을 쓰면 표시줄과 메시지가 한 줄에 엉킵니다. 로그 메시지와 겹치는 문제도 같은 원리로 다룹니다.

### 표 출력

`stats` 결과는 열을 맞춘 표가 읽기 좋습니다. 열이 몇 개뿐이면 `format!`의 폭 지정(`{:<24}{:>10}`)으로 충분하고, 테두리나 줄바꿈이 필요하면 comfy-table, tabled 같은 표 크레이트를 고려합니다. 한글처럼 폭이 넓은 문자가 섞이면 문자 수와 화면 폭이 달라 열이 어긋난다는 점에 주의합니다. 사람용 표는 스크립트가 파싱하기 어려우므로, 기계가 읽을 출력은 `--json` 같은 별도 형식 옵션으로 나누고 표 모양은 바꿔도 되는 영역으로 둡니다.

### TUI와 대화형 프롬프트

화면 전체를 다시 그리고 키 입력에 반응해야 할 때만 ratatui 같은 TUI 프레임워크를 고려합니다. 로그를 실시간으로 훑는 대화형 뷰어라면 맞지만, 파이프 친화 도구인 logsift에는 대부분 필요 없습니다.

사용자에게 물어봐야 할 때는 dialoguer를 씁니다. 다만 stdin이 TTY가 아니면 묻지 않습니다. CI나 스크립트에서 프롬프트는 입력을 영원히 기다리게 만듭니다. `self-update`의 확인 질문은 `--yes`로 건너뛸 수 있게 하고, 비대화형 환경에서 `--yes`가 없으면 묻는 대신 오류로 끝냅니다.

```rust
use dialoguer::Confirm;
use std::io::IsTerminal;

let proceed = if args.yes {
    true
} else if std::io::stdin().is_terminal() {
    Confirm::new().with_prompt("logsift를 새 버전으로 바꿀까요?").interact()?
} else {
    anyhow::bail!("비대화형 환경입니다. 계속하려면 --yes를 주십시오");
};
```

#### 흔한 실수

- 색상을 무조건 켜서 파이프와 파일 출력에 ANSI 코드가 섞입니다. `grep`으로 다시 걸러도 일치하지 않는 원인이 됩니다.
- 진행 표시줄을 stdout에 그려 결과 데이터를 오염시킵니다.
- `NO_COLOR`를 무시하거나 `--color=never`를 줘도 일부 출력에 색이 남습니다. 색상 판단 지점을 한곳에 모으지 않아서 생깁니다.
- stderr가 TTY인지 확인하지 않아 CI 로그에 진행 표시줄 갱신이 수백 줄씩 남습니다.
- 비대화형 환경에서 프롬프트를 띄워 작업이 멈춥니다.

다음 장에서는 출력을 페이저로 넘기는 일을 포함해 logsift가 외부 프로세스를 부르고 자기 자신을 업데이트하는 방법을 다룹니다.

## 외부 프로세스 호출과 서명된 업데이트

logsift가 자기 프로세스 밖으로 손을 뻗는 경우는 두 가지입니다. 하나는 git이나 페이저(`less`) 같은 외부 도구를 실행하는 일이고, 다른 하나는 `logsift self-update`로 실행 중인 자기 바이너리를 새 버전으로 바꾸는 일입니다. 둘 다 잘못 만들면 보안 문제로 바로 이어집니다.

### 셸을 거치지 않고 실행하기

Python의 `subprocess.run([...])`처럼 Rust의 `std::process::Command`도 프로그램과 인자를 따로 받습니다. 사용자 입력을 `sh -c "git log --grep=" + pattern` 식으로 이어 붙이면 PATTERN에 `; rm -rf ~`가 들어올 때 셸이 그대로 실행합니다. 이것이 셸 인젝션입니다. 인자 배열로 넘기면 셸이 끼지 않으므로 특수 문자가 해석되지 않습니다.

```rust
use std::process::Command;
use anyhow::{bail, Context, Result};

pub fn git_log(pattern: &str) -> Result<Vec<u8>> {
    let out = Command::new("git")
        .args(["log", "--oneline", "--grep"])
        .arg(pattern) // 셸 해석 없이 인자 하나로 전달됩니다
        .output()
        .context("git을 실행하지 못했습니다")?;
    if !out.status.success() {
        let code = out.status.code(); // 시그널로 끝나면 None
        bail!("git 실패(종료 코드 {code:?}): {}", String::from_utf8_lossy(&out.stderr));
    }
    Ok(out.stdout) // 비 UTF-8일 수 있으므로 바이트 그대로 돌려줍니다
}
```

`output()`은 stdout과 stderr를 모두 메모리에 모은 뒤 돌려줍니다. 출력이 크거나 줄 단위로 흘려 처리해야 하면 `Stdio::piped()`와 `spawn()`으로 자식의 파이프를 직접 읽습니다. 사용자에게 그대로 보여 줄 출력은 `Stdio::inherit()`로 넘깁니다. Unix에서 시그널로 끝난 프로세스는 `code()`가 `None`이므로 이 경우를 따로 처리합니다. 외부 도구 실패는 위처럼 anyhow 문맥을 붙여 앞서 정한 종료 코드 규약으로 흘려보냅니다. Windows는 실행 파일 확장자와 PATH 검색 방식이 다르므로, 경로를 미리 찾아야 하면 which 계열 크레이트를 검토합니다(확인 필요).

### 페이저로 출력 넘기기

페이저는 stdout이 TTY일 때만 띄우고, `PAGER` 환경 변수가 있으면 그 값을 따릅니다. 자식의 stdin에 다 쓴 뒤에는 파이프를 닫아야 페이저가 입력의 끝을 압니다. 그다음 `wait()`로 종료를 기다립니다.

```rust
use std::io::{IsTerminal, Write};
use std::process::{Command, Stdio};

pub fn page(text: &[u8]) -> std::io::Result<()> {
    if !std::io::stdout().is_terminal() {
        return std::io::stdout().write_all(text);
    }
    let pager = std::env::var("PAGER").unwrap_or_else(|_| "less".into());
    let Ok(mut child) = Command::new(&pager).stdin(Stdio::piped()).spawn() else {
        return std::io::stdout().write_all(text); // 페이저가 없으면 바로 출력
    };
    if let Some(mut stdin) = child.stdin.take() {
        let _ = stdin.write_all(text); // 사용자가 q로 먼저 닫으면 BrokenPipe
    } // stdin이 여기서 drop되어 파이프가 닫힙니다
    child.wait()?;
    Ok(())
}
```

`PAGER="less -R"`처럼 값에 인자가 섞여 있으면 위 코드는 실패합니다. 셸에 넘기지 말고 셸 규칙으로 문자열을 나누는 크레이트(shell-words 등, 확인 필요)로 프로그램과 인자를 분리합니다.

### 타임아웃

`std::process::Command`에는 타임아웃 옵션이 없습니다. 방법은 세 가지입니다. `try_wait()`로 주기적으로 확인하다가 시간이 지나면 `kill()`하는 방법, wait-timeout 계열 크레이트(확인 필요), 그리고 이미 tokio 런타임을 띄우는 경로라면 `tokio::process::Command`를 `tokio::time::timeout`으로 감싸는 방법입니다. 어느 쪽이든 `kill()` 뒤에 반드시 `wait()`를 불러 좀비 프로세스를 회수합니다.

### 자기 업데이트의 흐름

`self-update`는 다음 순서를 따릅니다.

1. 최신 버전을 확인하고, 현재 버전보다 높을 때만 진행합니다.
2. 현재 플랫폼에 맞는 산출물을 고릅니다.
3. HTTPS로 내려받습니다. rustls 기반 클라이언트를 쓰고 TLS 검증은 끄지 않습니다. 진행 표시는 앞 장의 indicatif 진행 표시줄을 그대로 씁니다.
4. SHA-256 체크섬을 비교합니다.
5. 내장 공개 키로 서명을 검증합니다.
6. 원자적으로 바이너리를 교체하고 결과를 출력합니다.

HTTPS와 체크섬만으로는 부족합니다. 체크섬 파일이 바이너리와 같은 서버에 있으면 서버가 뚫렸을 때 공격자가 둘 다 바꿀 수 있습니다. 체크섬은 전송 중 손상을 잡을 뿐 출처를 보증하지 않습니다. 서명 검증에 쓰는 공개 키를 바이너리 안에 내장해 두면, 배포 서버가 장악되어도 개인 키 없이는 유효한 서명을 만들 수 없습니다. minisign(ed25519) 서명은 minisign-verify 같은 크레이트로 검증합니다(크레이트 이름과 API 확인 필요).

```rust
use minisign_verify::{PublicKey, Signature}; // API 확인 필요

const PUBKEY: &str = "RW..."; // 릴리스 서명용 공개 키(예시 자리 표시)

fn verify(bin: &[u8], sig_text: &str) -> anyhow::Result<()> {
    let pk = PublicKey::from_base64(PUBKEY)?;
    let sig = Signature::decode(sig_text)?;
    pk.verify(bin, &sig, false)?; // 실패하면 교체하지 않고 중단합니다
    Ok(())
}
```

서명 키를 교체하거나 잃어버릴 때를 대비해 공개 키를 여러 개 내장하고 그중 하나로 검증되면 통과시키는 방안도 있습니다. 키를 만들고 산출물에 서명하는 쪽은 다음 장의 범위입니다.

### 원자적 교체

검증을 통과한 바이너리는 `std::env::current_exe()`로 찾은 실행 파일과 같은 디렉터리에 임시 파일로 씁니다. 같은 파일 시스템이어야 rename이 원자적으로 동작하기 때문입니다. Unix에서는 임시 파일에 실행 권한을 준 뒤 rename하면 실행 중인 프로세스에 영향 없이 교체됩니다. Windows는 실행 중인 exe를 덮어쓸 수 없어 기존 파일 이름을 먼저 바꾸는 우회가 필요합니다. 이 플랫폼 차이를 감싼 self-replace 크레이트나, 다운로드부터 교체까지 묶은 self_update 크레이트가 선택지입니다(이름과 동작 확인 필요).

### 자기 업데이트를 꺼야 할 때

Homebrew, 배포판 패키지, `cargo install`로 설치한 바이너리를 logsift가 직접 덮어쓰면 패키지 관리자가 기록한 상태와 실제 파일이 어긋납니다. 실행 파일 경로가 패키지 관리자 경로 아래에 있거나 쓰기 권한이 없으면 교체하지 않고 해당 패키지 관리자의 업그레이드 명령을 안내합니다. 경로로 설치 방식을 추정하는 휴리스틱은 틀릴 수 있으므로, 패키지를 만드는 쪽이 빌드할 때 `self-update` 피처를 빼서 기능 자체를 없앨 수 있게 해 둡니다.

```toml
[features]
default = ["self-update"]
self-update = ["dep:minisign-verify"] # 버전 확인 필요한 의존성은 optional로 둡니다
```

업데이트 확인을 자동으로 한다면 네트워크 실패가 `search`나 `stats`를 막지 않게 하고, `logsift.toml`이나 `LOGSIFT_` 환경 변수로 끌 수 있게 합니다.

#### 흔한 실수

- `sh -c`에 사용자 입력을 문자열로 이어 붙여 셸 인젝션을 만듭니다.
- 출력 크기를 알 수 없는 명령에 `output()`을 써서 메모리를 끝없이 씁니다.
- `spawn()`이나 `kill()` 뒤에 `wait()`를 빠뜨려 좀비 프로세스를 남깁니다.
- 체크섬만 확인하고 서명 검증을 생략해 서버 장악에 무방비로 남습니다.
- 임시 파일을 `/tmp` 같은 다른 파일 시스템에 만들어 rename이 실패하거나 원자성이 깨집니다.

다음 장에서는 이 업데이트가 내려받을 산출물을 여러 플랫폼용으로 빌드하고 체크섬과 함께 배포하는 과정을 다룹니다.

## 빌드와 크로스 컴파일과 배포

이제 logsift를 내 컴퓨터 밖으로 내보낼 차례입니다. 단일 바이너리라는 Rust의 장점은 사용자가 그 바이너리를 쉽게 받아 실행할 수 있어야 살아납니다. 이 장에서는 여러 플랫폼용 바이너리를 만들고, 자동 완성 파일과 man 페이지를 곁들여, 사용자 유형에 맞는 채널로 전달하는 흐름을 정리합니다.

### release 프로파일과 타깃 트리플

`cargo build`는 dev 프로파일로 빌드해 컴파일은 빠르지만 실행은 느립니다. 배포용은 `cargo build --release`로 만들고 산출물은 `target/release/logsift`에 생깁니다. release 프로파일은 기본으로 최적화를 켜고 디버그 단언(`debug_assert!`)과 정수 오버플로 검사를 끕니다. lto, codegen-units, strip 같은 튜닝은 다음 장에서 측정과 함께 다룹니다.

다른 플랫폼용으로 빌드하려면 타깃 트리플을 지정합니다. 트리플은 대략 아키텍처-벤더-OS-환경 순서입니다.

| 타깃 트리플 | 의미 |
| --- | --- |
| `x86_64-unknown-linux-gnu` | 64비트 리눅스, glibc 동적 링크 |
| `x86_64-unknown-linux-musl` | 64비트 리눅스, musl 정적 링크 |
| `aarch64-apple-darwin` | Apple Silicon macOS |
| `x86_64-pc-windows-msvc` | 64비트 Windows, MSVC 툴체인 |

`rustup target add <트리플>`은 그 타깃용 표준 라이브러리만 내려받습니다. 링커와 C 라이브러리는 따라오지 않으므로 링크 단계에서 실패하는 일이 흔합니다. cross 도구는 타깃별 툴체인이 갖춰진 컨테이너 안에서 빌드해 이 문제를 풉니다. Docker나 Podman이 있어야 합니다.

```sh
cargo install cross
cross build --release --target x86_64-unknown-linux-musl
cross build --release --target aarch64-unknown-linux-gnu
```

리눅스 배포에는 musl 타깃이 특히 쓸모 있습니다. 정적 링크라 실행 환경의 glibc 버전에 기대지 않고, 오래된 배포판이나 Alpine 같은 최소 이미지에서도 그대로 돕니다. 대신 musl 기본 메모리 할당자는 멀티스레드 할당이 많은 작업에서 glibc보다 느릴 수 있으므로, rayon으로 병렬 검색을 하는 logsift라면 측정해 보고 필요하면 다른 할당자를 검토합니다. macOS와 Windows는 로컬 크로스 컴파일이 까다롭습니다. SDK 라이선스와 링커 문제가 얽히기 때문에 CI에서 해당 OS 러너로 네이티브 빌드하는 편이 현실적입니다. Linux 러너는 cross로 리눅스 타깃 여럿을, macOS·Windows 러너는 각자의 타깃을 맡는 식으로 OS 매트릭스를 짭니다.

### 자동 완성과 man 페이지 생성

clap 정의가 이미 `src/cli.rs`에 있으므로 자동 완성 파일과 man 페이지를 손으로 쓸 필요가 없습니다. clap_complete는 bash, zsh, fish, PowerShell 등의 자동 완성 스크립트를, clap_mangen은 roff 형식 man 페이지를 같은 정의에서 만듭니다.

생성 시점은 두 가지로 고릅니다. build.rs는 빌드할 때마다 실행되고 결과를 `OUT_DIR`에 씁니다. 별도 명령 없이 늘 최신이지만, 빌드 스크립트가 `cli.rs`를 `include!`로 끌어와야 하고 `OUT_DIR` 경로가 해시를 포함해 패키징 단계에서 찾기 번거롭습니다. xtask 패턴은 작업 공간에 `xtask`라는 별도 바이너리 크레이트를 두고, `.cargo/config.toml`의 별칭으로 `cargo xtask` 명령을 만듭니다. 릴리스 직전에만 돌리면 되는 생성 작업은 xtask가 더 깔끔합니다. logsift는 xtask를 씁니다.

```toml
# .cargo/config.toml
[alias]
xtask = "run --package xtask --"

# xtask/Cargo.toml
[dependencies]
logsift = { path = ".." }
clap = "4"
clap_complete = "4"  # 버전 확인 필요
clap_mangen = "0"    # 버전 확인 필요
```

```rust
// xtask/src/main.rs
use clap::{CommandFactory, ValueEnum};
use clap_complete::{generate_to, Shell};
use logsift::cli::Cli;

fn main() -> std::io::Result<()> {
    let out = std::path::Path::new("target/dist-assets");
    std::fs::create_dir_all(out)?;

    let mut cmd = Cli::command();
    for &shell in Shell::value_variants() {
        generate_to(shell, &mut cmd, "logsift", out)?;
    }

    let mut man = Vec::new();
    clap_mangen::Man::new(cmd).render(&mut man)?;
    std::fs::write(out.join("logsift.1"), man)
}
```

`logsift::cli` 모듈이 라이브러리에서 공개돼 있어야 xtask가 `Cli`를 가져다 씁니다. 바이너리에 `logsift completions <SHELL>` 같은 숨은 하위 명령을 두어 사용자가 직접 생성하게 하는 방법도 있습니다.

### 배포 채널 고르기

채널은 사용자가 어떤 도구를 이미 갖췄는지를 기준으로 고릅니다.

- GitHub Releases: 타깃별 아카이브(바이너리, 자동 완성, man 페이지, 라이선스)와 체크섬 파일을 올립니다. 모든 채널의 원본이 되고, 9장의 `logsift self-update`도 여기서 체크섬과 서명을 받아 검증합니다.
- `cargo install logsift`: crates.io에 게시하면 Rust 툴체인이 있는 사용자가 소스에서 빌드해 설치합니다. 빌드 시간이 들고 툴체인이 없는 사용자는 쓸 수 없습니다.
- cargo-binstall: Releases에 미리 빌드된 바이너리를 찾아 내려받아 컴파일을 건너뜁니다. 아카이브 이름 규칙이나 `[package.metadata.binstall]` 설정으로 위치를 알려 줍니다(설정 키 확인 필요).
- Homebrew: 자체 tap 저장소에 formula를 두면 macOS와 리눅스 사용자가 `brew install`로 설치하고 업데이트도 brew가 맡습니다.

이 과정을 손으로 반복하면 실수가 쌓입니다. cargo-dist는 Cargo.toml에 배포 설정을 적어 두면 타깃별 빌드, 아카이브와 체크섬 생성, 설치 스크립트, Homebrew formula까지 만드는 CI 워크플로를 생성합니다. `cargo dist init`으로 시작하는데, 명령 이름과 지원 범위는 버전에 따라 달라졌으므로 공식 문서를 확인해야 합니다(확인 필요).

#### 흔한 실수

- glibc에 동적 링크한 바이너리를 최신 배포판에서 빌드해 배포해, 오래된 배포판 사용자가 glibc 버전 오류를 만납니다. musl 타깃이나 오래된 glibc 환경에서 빌드합니다.
- 자동 완성 파일을 clap 정의와 따로 손으로 관리하다가 옵션을 추가할 때 어긋납니다. 항상 `cli.rs`에서 생성합니다.
- build.rs에서 네트워크 접근이나 무거운 생성을 해 모든 빌드가 느려집니다. 릴리스 때만 필요한 일은 xtask로 옮깁니다.
- 아카이브 이름에서 타깃 트리플을 빼 `logsift.tar.gz`처럼 올려, cargo-binstall이나 self-update가 플랫폼에 맞는 파일을 찾지 못합니다.
- 체크섬 없이 바이너리만 올려 사용자와 self-update 모두 받은 파일을 검증할 수 없습니다.

빌드와 배포 흐름이 잡혔으니, 다음 장에서는 이렇게 만든 release 바이너리가 실제로 얼마나 빠른지 측정하고 프로파일을 튜닝합니다.

## 성능 측정과 최적화

빌드와 배포까지 갖춘 logsift를 더 빠르게 만들 차례입니다. 성능 작업의 첫 원칙은 추측하지 말고 측정부터 하는 것입니다. 느리다고 짐작한 곳이 실제 병목인 경우는 생각보다 드뭅니다. 그래서 최적화 전후를 같은 입력, 같은 빌드 설정, 같은 기계에서 비교합니다.

### 측정은 두 층위로

명령 전체의 실행 시간은 hyperfine으로 잽니다. 워밍업 실행 뒤 여러 번 반복해 평균과 편차를 보여 주고, 여러 명령을 한 번에 비교합니다. 이전 버전이나 grep 같은 다른 도구를 나란히 놓으면 개선 폭을 판단하기 쉽습니다.

```sh
hyperfine --warmup 3 \
  'logsift search ERROR big.log' \
  'grep ERROR big.log'
```

함수 단위는 criterion으로 잽니다. Python의 timeit이나 pytest-benchmark, Go의 `testing.B`에 해당합니다. 벤치마크는 `benches/` 디렉터리에 두고 `cargo bench`로 실행합니다. 벤치마크 코드는 라이브러리 크레이트의 공개 함수만 부를 수 있으므로, 로직을 `lib.rs` 쪽에 둔 구조가 여기서도 도움이 됩니다.

```toml
[dev-dependencies]
criterion = "0.5"  # 버전 확인 필요

[[bench]]
name = "search"
harness = false
```

```rust
// benches/search.rs
use criterion::{criterion_group, criterion_main, Criterion};
use std::hint::black_box; // 안정화 버전 확인 필요

fn bench_search(c: &mut Criterion) {
    let input = include_str!("../tests/data/sample.log");
    c.bench_function("search ERROR", |b| {
        b.iter(|| logsift::search::count_matches(black_box(input), "ERROR"))
    });
}

criterion_group!(benches, bench_search);
criterion_main!(benches);
```

`black_box`는 컴파일러가 결과를 쓰지 않는 계산을 통째로 없애 버리는 일을 막습니다. `count_matches`는 예시용 함수 이름입니다.

### 프로파일링으로 원인 찾기

측정에서 느린 명령을 찾았다면 시간이 어디에 쓰이는지 프로파일러로 확인합니다. 리눅스에서는 perf가 기본이고, cargo flamegraph는 perf 결과를 플레임 그래프 SVG로 그려 줍니다. macOS와 Windows 지원 범위는 확인 필요입니다.

```sh
cargo install flamegraph
CARGO_PROFILE_RELEASE_DEBUG=true cargo flamegraph --bin logsift -- search ERROR big.log
# 또는 perf를 직접
perf record -g target/release/logsift search ERROR big.log
perf report
```

릴리스 빌드에 디버그 심볼이 없으면 함수 이름이 보이지 않습니다. 위처럼 환경 변수로 켜거나 `[profile.release] debug = true`를 프로파일링 동안만 둡니다.

### CLI에서 흔한 병목 네 가지

**버퍼 없는 I/O.** 파일을 바이트 단위로 읽거나 쓰면 시스템 호출이 폭증합니다. BufReader와 BufWriter로 감싸는 기본 사용법은 s04에서 다뤘습니다.

**줄마다 생기는 String 할당.** `BufRead::lines()`는 줄마다 새 `String`을 할당합니다. 버퍼 하나를 재사용하면 할당이 사라집니다.

```rust
let mut line = String::new();
while reader.read_line(&mut line)? > 0 {
    if re.is_match(&line) { /* ... */ }
    line.clear();
}
```

비 UTF-8 로그까지 다룬다면 `read_until(b'\n', &mut buf)`로 바이트 슬라이스를 다루고 `regex::bytes::Regex`로 맞추는 편이 변환 비용도 줄입니다.

**정규식 반복 컴파일.** `Regex::new`는 비싼 작업입니다. 루프 안에서 부르지 말고 한 번만 만들어 넘깁니다. 고정 패턴이라면 `std::sync::LazyLock`이나 `OnceLock`으로 처음 쓸 때 한 번만 컴파일합니다(각 타입이 안정화된 Rust 버전은 확인 필요).

```rust
// 고치기 전: 줄마다 컴파일
for line in lines { if Regex::new(pat)?.is_match(&line) { /* ... */ } }

// 고친 후: 한 번만 컴파일
let re = Regex::new(pat)?;
for line in lines { if re.is_match(&line) { /* ... */ } }
```

**println! 잠금.** `println!`은 호출마다 stdout 잠금을 얻고, Rust 표준 라이브러리의 stdout은 줄 단위로 버퍼링하므로 출력이 파이프나 파일로 가도 줄마다 쓰기 호출이 생깁니다. 잠금을 한 번 얻어 BufWriter로 감싸고 `writeln!`으로 씁니다.

```rust
use std::io::{self, BufWriter, Write};

let mut out = BufWriter::new(io::stdout().lock());
for hit in hits {
    writeln!(out, "{hit}")?;
}
out.flush()?;
```

### release 프로파일 튜닝과 바이너리 크기

s10에서 본 release 프로파일 기본값 위에 다음 설정을 더할 수 있습니다.

```toml
[profile.release]
lto = "fat"          # 또는 "thin"
codegen-units = 1
panic = "abort"
strip = true
# opt-level = "z"    # 크기를 우선할 때 ("s"도 있음)
```

| 설정 | 얻는 것 | 내주는 것 |
| --- | --- | --- |
| `lto` | 크레이트 경계를 넘는 최적화, 크기 감소 | 링크 시간 증가("thin"이 절충안입니다) |
| `codegen-units = 1` | 최적화 기회 증가 | 병렬 코드 생성이 줄어 빌드가 느려집니다 |
| `panic = "abort"` | 되감기 코드가 빠져 크기 감소 | panic 때 소멸자가 돌지 않고 `catch_unwind`가 무력해집니다 |
| `strip = true` | 심볼 제거로 크기 감소 | 배포 바이너리의 백트레이스에 함수 이름이 보이지 않습니다 |
| `opt-level = "z"`/`"s"` | 크기 감소 | 실행 속도가 떨어질 수 있습니다 |

효과의 크기는 프로젝트마다 다르므로 설정을 하나씩 바꾸며 hyperfine과 파일 크기로 확인합니다. 어떤 크레이트가 크기를 많이 차지하는지는 `cargo bloat --release --crates`로 확인합니다(설치와 옵션은 확인 필요). 쓰지 않는 의존성 피처를 끄는 방법은 s12에서 공급망 관점으로 다룹니다.

### 시작 시간

logsift처럼 스크립트 안에서 짧게 여러 번 불리는 CLI에서는 처리 속도보다 시작 비용이 체감 속도를 정합니다. tokio 런타임 생성, 설정 파일 탐색, 정규식 컴파일 같은 초기화는 그 작업이 필요한 하위 명령에서만 늦게 합니다. `stats`만 실행하는데 `self-update`용 런타임을 띄울 이유는 없습니다. 시작 비용은 `hyperfine 'logsift --help'`나 빈 입력을 주는 실행으로 따로 재면 드러납니다.

#### 흔한 실수

- debug 빌드로 측정합니다. `cargo run`의 기본은 debug이므로 반드시 `--release` 바이너리를 잽니다.
- 워밍업과 반복 없이 한 번만 재고 결론을 냅니다. 편차를 보지 않으면 잡음을 개선으로 착각합니다.
- 측정 없이 LTO와 `codegen-units = 1`부터 켭니다. 병목이 알고리즘이나 I/O라면 빌드 시간만 늘어납니다.
- 디버그 심볼 없이 flamegraph를 그려 주소만 가득한 그래프를 얻습니다.
- 파일 캐시 상태를 통제하지 않고 I/O를 잽니다. 첫 실행과 이후 실행은 캐시 때문에 결과가 크게 다르므로 워밍업으로 맞추거나 hyperfine의 `--prepare`로 매번 같은 상태를 만듭니다.

빠르고 작은 바이너리를 만들었다면, 다음 장에서는 그 바이너리에 들어가는 의존성과 코드가 안전한지 점검합니다.

## 보안과 의존성 관리

CLI 도구는 사용자 컴퓨터에서 사용자 권한으로 돌아갑니다. 그래서 logsift가 끌어온 크레이트 하나에 문제가 있거나 입력 처리에 빈틈이 있으면 그 피해는 사용자 파일과 비밀 값까지 닿습니다. 이 장은 위험을 두 갈래로 나눠 봅니다. 하나는 의존성으로 들어오는 공급망 위험이고, 다른 하나는 우리 코드가 경로, 임시 파일, 비밀 값을 다루는 방식에서 생기는 위험입니다.

### 의존성 고정과 감사

logsift 같은 바이너리 크레이트는 `Cargo.lock`을 저장소에 커밋합니다. 그래야 누가 언제 빌드해도 같은 버전 조합이 나오고, 감사 도구가 실제로 배포되는 버전을 검사합니다. 라이브러리는 사용하는 쪽이 버전을 결정하므로 예전에는 lock 파일을 커밋하지 않는 관례가 있었지만, 바이너리에는 이 관례가 해당하지 않습니다. Node.js의 `package-lock.json`, Python의 고정된 requirements 파일과 같은 역할입니다.

알려진 취약점은 `cargo audit`로 찾습니다. RustSec 권고 데이터베이스와 `Cargo.lock`을 대조해 취약한 버전, 유지보수가 끊긴 크레이트, 철회(yank)된 버전을 알려 줍니다.

```sh
cargo install cargo-audit
cargo audit
```

`cargo deny`는 범위가 더 넓습니다. 권고 검사에 더해 라이선스 허용 목록, 같은 크레이트의 중복 버전, 허용하지 않은 출처(모르는 레지스트리나 git 저장소)를 한 설정 파일로 검사합니다.

```toml
# deny.toml (cargo deny init으로 만든 뒤 고칩니다. 키 이름은 사용하는 버전 문서에서 확인 필요)
[licenses]
allow = ["MIT", "Apache-2.0", "BSD-3-Clause"]

[bans]
multiple-versions = "warn"

[sources]
unknown-registry = "deny"
unknown-git = "deny"
```

두 도구는 개발자 손으로 가끔 돌리는 것보다 CI에 넣어 정기적으로 돌릴 때 의미가 있습니다. 파이프라인 구성은 다음 장에서 다룹니다. cargo-vet은 접근이 다릅니다. "이 크레이트의 이 버전을 사람이 검토했다"는 감사 기록을 저장소에 남기고, 신뢰하는 다른 조직의 기록을 가져와 검토 부담을 나눕니다. 취약점 목록을 기다리지 않고 신뢰를 직접 쌓는 방식이라 의존성이 많은 조직에서 검토할 만합니다.

### 피처로 의존성 표면 줄이기

감사보다 확실한 방법은 애초에 덜 끌어오는 것입니다. 많은 크레이트가 기본 피처로 쓰지 않는 기능까지 켜 둡니다. `default-features = false`로 끄고 필요한 피처만 켭니다.

```toml
[dependencies]
clap = { version = "4", features = ["derive", "env"] }
tokio = { version = "1", default-features = false, features = ["rt", "net", "time"] }  # 버전 확인 필요
```

`cargo tree`로 의존성 그래프를 보고, `cargo tree -d`로 중복 버전을 찾습니다. 어떤 크레이트가 무엇을 끌어오는지 보이면 줄일 곳도 보입니다. 같은 작업이 바이너리 크기를 줄이는 효과는 앞 장에서 짚었습니다.

### unsafe와 코드 쪽 위험

logsift가 하는 일(파일 읽기, 정규식 검색, 집계)에는 unsafe가 필요하지 않습니다. `src/lib.rs`와 `src/main.rs` 맨 위에 `#![forbid(unsafe_code)]`를 두면 우리 코드에 unsafe가 들어오는 순간 컴파일이 멈춥니다. 의존성 안의 unsafe까지 막지는 못하므로, 그 부분은 위의 감사 도구로 다룹니다.

CLI 특유의 위험은 세 가지를 먼저 봅니다.

- 경로 순회: 설정 파일이나 입력에서 받은 상대 경로를 기준 디렉터리에 붙여 쓸 때 `../../`가 섞이면 의도하지 않은 위치로 나갑니다. 기준 디렉터리 안에 머물러야 하는 경로라면 `canonicalize`로 정규화한 뒤 기준 경로로 시작하는지 확인합니다. `canonicalize`는 경로가 실제로 있어야 하고 심볼릭 링크를 풀어 버린다는 점을 함께 고려합니다.
- 심볼릭 링크 추종: 디렉터리를 순회하며 링크를 무조건 따라가면 순환에 빠지거나 의도한 범위 밖 파일을 읽습니다. `walkdir`와 `ignore` 모두 링크 추종을 옵션으로 두므로 logsift는 기본값을 끄고 사용자가 명시할 때만 켭니다.
- 임시 파일 경쟁(TOCTOU): `/tmp/logsift.tmp`처럼 예측 가능한 이름을 확인하고 만드는 사이에 다른 프로세스가 같은 이름으로 링크를 심을 수 있습니다. 이름 생성과 파일 생성을 한 번에 처리하는 `tempfile` 크레이트를 씁니다.

셸 인젝션은 외부 프로세스 호출을 다룬 장의 원칙(셸을 거치지 않고 인자 배열로 넘기기)을 그대로 따릅니다.

### 비밀 값 다루기

원격 로그를 읽는 토큰 같은 비밀 값은 로그, 오류 메시지, `Debug` 출력 어디에도 남기지 않습니다. `#[derive(Debug)]`를 붙인 설정 구조체를 `tracing::debug!("{:?}", config)`로 찍으면 토큰도 함께 나갑니다. 감싼 타입을 만들어 `Debug`를 직접 구현합니다(같은 일을 하는 secrecy 계열 크레이트도 있습니다. 이름과 API 확인 필요).

```rust
pub struct Secret(String);

impl std::fmt::Debug for Secret {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("Secret(***)")
    }
}

impl Secret {
    pub fn expose(&self) -> &str {
        &self.0
    }
}
```

비밀 값을 명령줄 인자로 받으면 같은 시스템의 다른 사용자가 프로세스 목록에서 볼 수 있고 셸 기록에도 남습니다. `LOGSIFT_` 접두어 환경 변수나 `logsift.toml`로 받고, 설정 파일에 비밀 값이 있다면 Unix에서 소유자만 읽을 수 있는 권한인지 확인해 경고합니다. `LogsiftError` 변형에 비밀 값을 필드로 넣지 않는 것도 같은 원칙입니다.

### 퍼징

로그 줄 파서와 설정 파서는 신뢰할 수 없는 입력을 받는 곳이라 퍼징하기 좋은 대상입니다. `cargo fuzz`는 libFuzzer 기반으로 무작위 입력을 만들어 panic이나 무한 루프를 찾습니다. nightly 툴체인이 필요한지는 사용하는 버전에서 확인 필요입니다.

```sh
cargo install cargo-fuzz
cargo fuzz init
cargo fuzz add parse_line
cargo fuzz run parse_line
```

```rust
// fuzz/fuzz_targets/parse_line.rs
#![no_main]
use libfuzzer_sys::fuzz_target;

fuzz_target!(|data: &[u8]| {
    let _ = logsift::search::parse_line(data);
});
```

파서가 `lib.rs` 쪽 공개 함수로 나와 있어야 fuzz target에서 부를 수 있습니다. 위의 `parse_line`은 설명용 이름이므로 실제 파서 함수에 맞춥니다.

#### 흔한 실수

- 바이너리 크레이트에서 `Cargo.lock`을 `.gitignore`에 넣어 빌드마다 다른 버전이 들어옵니다.
- `cargo audit` 경고를 원인을 보지 않고 무시 목록에 추가하고, 다시 검토하지 않습니다.
- 토큰이 든 설정 구조체를 `{:?}`로 로그에 찍습니다.
- 디렉터리 순회에서 심볼릭 링크를 무조건 따라가 범위 밖 파일을 읽거나 순환에 빠집니다.
- 기본 피처를 그대로 두어 쓰지 않는 TLS, 압축 같은 의존성까지 끌어옵니다.

의존성과 코드의 위험을 관리할 도구를 갖췄으니, 다음 장에서는 이 점검을 CI와 릴리스 절차에 넣어 꾸준히 운영하는 방법을 다룹니다.

## 유지보수와 릴리스 운영

logsift를 한 번 배포하면 그다음부터는 사용자의 셸 스크립트, cron 작업, CI 파이프라인이 이 도구에 기대기 시작합니다. 이 장은 그런 기대를 깨지 않으면서 계속 고치고 내보내는 방법을 다루고, 핸드북 전체를 점검 목록으로 마무리합니다.

### CLI의 공개 인터페이스와 SemVer

라이브러리에서는 공개 API가 SemVer의 기준입니다. CLI에서는 사용자가 명령줄과 출력으로 도구를 쓰므로 공개 인터페이스의 범위가 다릅니다. logsift라면 다음이 모두 공개 인터페이스입니다.

- 하위 명령(subcommand)과 옵션 이름, 인자를 생략했을 때의 기본 동작
- 기계가 읽는 출력의 형식(예: JSON 출력을 둔다면 그 필드 구성)
- 종료 코드 규약(0 성공, 1 일치 없음/일반 오류, 2 사용법 오류)
- `logsift.toml`의 키와 `LOGSIFT_` 환경 변수 이름

이 기준으로 버전을 나누면 판단이 쉬워집니다. 옵션을 지우거나 이름을 바꾸는 것, 일치가 없을 때 종료 코드를 1에서 0으로 바꾸는 것은 주 버전 변경입니다. `search`에 새 옵션을 더하거나 `stats`에 새 집계 항목을 추가하는 것은 부 버전, 동작을 바꾸지 않는 버그 수정은 수 버전입니다.

애매한 부분은 사람용 출력의 문구입니다. 정렬 방식이나 문장 하나를 바꿔도 그 출력을 `grep`하던 스크립트는 깨집니다. 사람용 출력까지 호환을 보장할지는 프로젝트가 정해 README에 밝혀 둡니다. 흔한 선택은 "사람용 출력은 바뀔 수 있으니 스크립트에서는 기계용 형식을 쓰라"고 적어 두는 것입니다. 출력이 바뀌었는지는 s07에서 만든 스냅샷 테스트가 먼저 알려 줍니다.

1.0 이전에는 해석이 조금 다릅니다. SemVer는 0.x 버전에서 어떤 변경이든 허용하고, Cargo는 0.x에서 부 버전이 올라가면(예: 0.3에서 0.4로) 호환되지 않는 변경으로 취급합니다. logsift를 0.x로 운영하는 동안에는 깨지는 변경을 부 버전으로, 나머지를 수 버전으로 올립니다.

### CHANGELOG와 릴리스 자동화

변경 기록은 사람이 읽는 문서입니다. 커밋 로그를 그대로 붙이면 "리팩터링", "오타 수정" 사이에 사용자가 알아야 할 변경이 묻힙니다. Keep a Changelog 형식은 맨 위에 `Unreleased` 절을 두고, 변경을 Added, Changed, Deprecated, Removed, Fixed, Security 범주로 나눕니다.

```markdown
## [Unreleased]
### Added
- `stats`에 `--by-hour` 옵션 추가

### Deprecated
- `search --ignore-case`의 옛 이름 `--nocase`는 다음 주 버전에서 제거됩니다
```

버전 올리기, 태그, crates.io 게시를 손으로 하면 순서를 틀리기 쉽습니다. 이를 자동화하는 도구로 cargo-release와 release-plz가 있습니다. cargo-release는 개발자가 로컬에서 한 명령으로 `Cargo.toml` 버전 수정, 커밋, 태그, 게시를 차례로 실행합니다(구체 명령과 플래그는 확인 필요). release-plz는 CI에서 돌아가며 커밋 기록을 보고 버전과 변경 기록을 갱신한 릴리스 PR을 만들고, 그 PR을 병합하면 게시합니다. 릴리스를 한 사람이 가끔 낸다면 cargo-release가 단순하고, 여러 사람이 PR로 일하는 저장소라면 release-plz의 흐름이 리뷰 과정에 잘 맞습니다. 어느 쪽이든 바이너리 빌드와 배포 채널 업로드는 s10의 cargo-dist 워크플로를 태그 푸시로 호출하는 구조로 둡니다.

### CI 구성과 MSRV

CI는 포맷, 린트, 테스트를 Linux, macOS, Windows에서 모두 돌립니다. 경로 구분자, 줄 끝 문자, stdin 처리가 OS마다 달라 Linux에서만 통과하는 테스트가 생기기 때문입니다.

```yaml
# 액션 이름과 버전은 확인 필요
name: ci
on: [push, pull_request]
jobs:
  test:
    strategy:
      matrix:
        os: [ubuntu-latest, macos-latest, windows-latest]
    runs-on: ${{ matrix.os }}
    steps:
      - uses: actions/checkout@v4
      - uses: dtolnay/rust-toolchain@stable
        with:
          components: rustfmt, clippy
      - run: cargo fmt --check
      - run: cargo clippy --all-targets -- -D warnings
      - run: cargo test
  msrv:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: dtolnay/rust-toolchain@master
        with:
          toolchain: "1.xx" # Cargo.toml의 rust-version과 맞춤, 확인 필요
      - run: cargo build --locked
```

`-D warnings`는 clippy 경고를 오류로 다뤄 경고가 쌓이지 않게 합니다. s12의 `cargo audit`와 `cargo deny`는 이 파일에 잡 하나로 더하고, 새 권고가 나오는 경우를 대비해 예약 실행으로도 돌립니다.

MSRV(최소 지원 Rust 버전)는 `Cargo.toml`의 `rust-version` 필드로 선언합니다.

```toml
[package]
rust-version = "1.xx" # 실제 값은 확인 필요
```

선언만 하면 의미가 없으므로 위 `msrv` 잡처럼 그 툴체인으로 실제로 빌드합니다. 올리는 기준도 문서에 적습니다. 예를 들어 "MSRV는 부 버전 릴리스에서만 올리고 CHANGELOG의 Changed에 적는다"고 정해 두면, 오래된 툴체인으로 `cargo install`하는 사용자가 놀라지 않습니다.

### 사용 중단 절차

옵션 이름을 바꾸고 싶을 때 옛 이름을 바로 지우면 사용자 스크립트가 사용법 오류(종료 코드 2)로 깨집니다. 절차는 세 단계입니다. 먼저 새 이름을 추가하고 옛 이름은 숨긴 별칭으로 남깁니다. clap derive에서는 `#[arg(long = "ignore-case", alias = "nocase")]`처럼 `alias`로 도움말에 보이지 않는 별칭을 둡니다(세부 API는 확인 필요). 옛 이름으로 들어온 경우를 구분해 stderr에 경고를 내려면 옛 이름을 별도 숨김 인자로 정의하는 방식이 필요할 수 있습니다. 다음으로 CHANGELOG의 Deprecated에 제거 예정 버전을 적습니다. 마지막으로 다음 주 버전에서 옛 이름을 지우고 Removed에 기록합니다.

### 이슈 템플릿과 진단 정보

버그 리포트의 품질은 템플릿이 정합니다. logsift의 이슈 템플릿에는 다음 항목을 요구합니다.

- 재현 명령과 입력 예시(가능하면 최소화한 로그 몇 줄)
- 기대한 출력과 실제 출력, 종료 코드(`echo $?`)
- `logsift --version`의 상세 출력
- OS와 아키텍처, 설치 방법(Homebrew, `cargo install`, 릴리스 아카이브 등)

설치 방법은 self-update 관련 문제를 가를 때 특히 필요합니다. 상세 버전 출력에 커밋 해시와 빌드 타깃을 넣는 방법은 s06에서 다뤘습니다.

#### 흔한 실수

- **출력 형식을 몰래 바꿈**: 수 버전에서 기계용 출력의 필드 이름을 바꿔 사용자 파이프라인을 깨뜨립니다. 스냅샷 변경을 리뷰할 때 공개 인터페이스 변경인지 함께 판단합니다.
- **CHANGELOG 없이 태그만 올림**: 사용자는 무엇이 바뀌었는지 커밋을 뒤져야 합니다. `Unreleased` 절을 PR마다 갱신하는 습관을 들입니다.
- **CI를 Linux에서만 돌림**: Windows 경로나 줄 끝 문자 문제가 릴리스 뒤에야 드러납니다.
- **MSRV를 선언만 하고 검증하지 않음**: 새 문법이나 의존성 업데이트로 선언한 버전에서 빌드가 깨져도 아무도 모릅니다.
- **경고 없이 옵션 제거**: 별칭과 Deprecated 기록을 거치지 않으면 부 버전 업데이트가 사실상 깨지는 변경이 됩니다.

### 마무리 체크리스트

logsift 같은 CLI를 내보내기 전에 장마다 내린 결정을 점검합니다.

- [ ] `main.rs`는 얇은 진입점이고 로직은 `lib.rs` 아래에 있는가 (s01)
- [ ] clap derive로 하위 명령을 정의했고, 기본값 < 설정 파일 < `LOGSIFT_` 환경 변수 < 인자 순으로 병합하는가 (s02)
- [ ] 라이브러리는 `LogsiftError`, 바이너리는 `anyhow::Result`를 쓰고, `main`이 종료 코드 규약대로 `ExitCode`를 반환하는가 (s03)
- [ ] 경로가 없거나 `-`이면 stdin을 읽고, BrokenPipe에서 조용히 끝나는가 (s04)
- [ ] CPU 바운드는 rayon, I/O 바운드는 tokio로 나눴고 Ctrl-C를 처리하는가 (s05)
- [ ] 결과는 stdout, 진단은 stderr로 가고 `-v`/`-q`와 `RUST_LOG`의 우선순위가 정해져 있는가 (s06)
- [ ] 단위·통합·스냅샷 테스트가 종료 코드와 출력을 검증하는가 (s07)
- [ ] TTY가 아니거나 `NO_COLOR`가 설정되면 색상과 진행 표시줄을 끄는가 (s08)
- [ ] 외부 프로세스를 셸 없이 호출하고, self-update가 서명을 검증하는가 (s09)
- [ ] 타깃별 바이너리, 자동 완성, man 페이지가 릴리스에 함께 올라가는가 (s10)
- [ ] 최적화 전에 hyperfine이나 criterion으로 측정했는가 (s11)
- [ ] `Cargo.lock`을 커밋하고 `cargo audit`와 `cargo deny`를 CI에서 돌리는가 (s12)
- [ ] 공개 인터페이스, CHANGELOG, MSRV, 사용 중단 절차가 문서로 남아 있는가 (s13)

이 목록을 저장소의 릴리스 절차 문서에 옮겨 두고 릴리스마다 다시 확인하면, 독자의 CLI도 첫 배포 이후 오래 믿고 쓸 수 있는 도구로 유지됩니다.

