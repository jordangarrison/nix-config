{
  lib,
  fetchPypi,
  python3Packages,
  versionCheckHook,
}:
let
  # FreeHand requires anthropic >=1.13,<2. Keep this SDK private to FreeHand:
  # our nixpkgs has 1.6 and newer nixpkgs already carries 2.x.
  anthropic = python3Packages.buildPythonPackage (finalAttrs: {
    pname = "anthropic";
    version = "1.17.0";
    format = "wheel";
    src = fetchPypi {
      inherit (finalAttrs) pname version;
      format = "wheel";
      python = "py3";
      dist = "py3";
      hash = "sha256-zLmLheGhT4HPHiujSDk/NB80K62eB+AU+WybafhTqqc=";
    };
    dependencies = with python3Packages; [
      anyio
      docstring-parser
      httpx2
      jiter
      opentelemetry-api
      pydantic
      sniffio
      typing-extensions
    ];
    pythonImportsCheck = [ "anthropic" ];
  });

  # FreeHand resizes attachments with Pillow 13. Drop this local pin once
  # nixpkgs ships a compatible version.
  pillow = python3Packages.pillow.overridePythonAttrs (old: rec {
    version = "13.0.0";
    src = fetchPypi {
      inherit (old) pname;
      inherit version;
      hash = "sha256-zc0bolgXj3NW10FwyagbpOq2pdVXSLxAKloqb+a+NRA=";
    };
  });
in
python3Packages.buildPythonApplication (finalAttrs: {
  # The PyPI name: nixpkgs checks that the two match.
  pname = "freehand-ai";
  version = "0.1.6";
  pyproject = true;

  src = fetchPypi {
    pname = "freehand_ai";
    inherit (finalAttrs) version;
    hash = "sha256-gynoSpiX08FuYjVEYr0PnA/ALiV1Gt3XyBlcZP3Fr7U=";
  };

  build-system = [ python3Packages.setuptools ];
  dependencies = [
    anthropic
    pillow
    python3Packages.prompt-toolkit
    python3Packages.rich
  ];

  pythonImportsCheck = [ "freehand.acp" ];
  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Microsoft FreeHand coding agent with ACP over stdio";
    homepage = "https://github.com/microsoft/FreeHand";
    license = lib.licenses.mit;
    mainProgram = "freehand";
  };
})
