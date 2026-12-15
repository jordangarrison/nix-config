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
in
python3Packages.buildPythonApplication (finalAttrs: {
  pname = "freehand";
  version = "0.1.5";
  pyproject = true;

  src = fetchPypi {
    pname = "freehand_ai";
    inherit (finalAttrs) version;
    hash = "sha256-9WF6mzpYEI8ZFKGKYbIoFOuwxP83rvl1MxVtgepogDc=";
  };

  build-system = [ python3Packages.setuptools ];
  dependencies = [
    anthropic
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
