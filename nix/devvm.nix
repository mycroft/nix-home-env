{
  buildGoModule,
  fetchFromGitea,
  gitMinimal,
  installShellFiles,
  lib,
}:
buildGoModule rec {
  pname = "devvm";
  version = "0.6.0";

  src = fetchFromGitea {
    domain = "git.mkz.me";
    owner = "mycroft";
    repo = "devvm";
    rev = "v${version}";
    hash = "sha256-9Rc2B2WQVbYINWyArfzqUKZNCxbsifbXzI4M52Qz8Eo=";
  };

  vendorHash = "sha256-iZIH9iKXXGHQ31/SMMDEjhZVmmt+dWq9Vb3mqbRsh28=";

  # Go would read it from Git, which the sources do not have.
  ldflags = [
    "-s"
    "-X git.mkz.me/mycroft/devvm/internal/version.release=v${version}"
  ];

  nativeBuildInputs = [ installShellFiles ];
  nativeCheckInputs = [ gitMinimal ];

  postInstall = ''
    installShellCompletion --cmd devvm \
      --bash <($out/bin/devvm completion bash) \
      --fish <($out/bin/devvm completion fish) \
      --zsh <($out/bin/devvm completion zsh)
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    [[ $($out/bin/devvm version) == v${version} ]]
  '';

  # QEMU, pasta, nft and OpenSSH come from the system, like KVM: see the README of devvm.
  meta = {
    description = "Run disposable NixOS VMs for AI agents";
    homepage = "https://git.mkz.me/mycroft/devvm";
    mainProgram = "devvm";
    platforms = [ "x86_64-linux" ];
  };
}
