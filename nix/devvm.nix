{
  buildGoModule,
  fetchFromGitea,
  gitMinimal,
  installShellFiles,
  lib,
}:
buildGoModule rec {
  pname = "devvm";
  version = "0.2.0";

  src = fetchFromGitea {
    domain = "git.mkz.me";
    owner = "mycroft";
    repo = "devvm";
    rev = "v${version}";
    hash = "sha256-OxDJ56rVzFNeosXPg8I7GJRj3GpOhiXFI6Yd+VoKyCA=";
  };

  vendorHash = "sha256-JNapHhyifjGBBOSBIxTopMDK+vyYdLCGucEmAgvtIQM=";

  ldflags = [ "-s" ];

  nativeBuildInputs = [ installShellFiles ];
  nativeCheckInputs = [ gitMinimal ];

  postInstall = ''
    installShellCompletion --cmd devvm \
      --bash <($out/bin/devvm completion bash) \
      --fish <($out/bin/devvm completion fish) \
      --zsh <($out/bin/devvm completion zsh)
  '';

  # QEMU, pasta, nft and OpenSSH come from the system, like KVM: see the README of devvm.
  meta = {
    description = "Run disposable NixOS VMs for AI agents";
    homepage = "https://git.mkz.me/mycroft/devvm";
    mainProgram = "devvm";
    platforms = [ "x86_64-linux" ];
  };
}
