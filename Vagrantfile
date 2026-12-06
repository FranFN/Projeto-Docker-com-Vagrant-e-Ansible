Vagrant.configure("2") do |config|
  config.vm.box = "debian/bookworm64"
  config.vm.hostname = "francisco.kalel"

  # Desativa a geração/substituição automática de chaves SSH
  config.ssh.insert_key = false

  # Desabilita a verificação/atualização de Guest Additions (caso o plugin esteja instalado)
  if Vagrant.has_plugin?("vagrant-vbguest")
    config.vbguest.auto_update = false
  end

  # Rede privada com IP fixo (substituir XY pelos dígitos das matrículas)
  config.vm.network "private_network", ip: "192.168.56.110"

  # Configurações do VirtualBox
  config.vm.provider "virtualbox" do |vb|
    vb.memory = "1024"
  end

  # Provisionamento automático via Ansible
  config.vm.provision "ansible" do |ansible|
    ansible.playbook = "playbook_ansible.yml"
  end
end
