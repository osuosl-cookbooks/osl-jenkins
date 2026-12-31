jdk_ver = '21'

control 'controller' do
  %w(
    dejavu-sans-fonts
    fontconfig
    jenkins
    haproxy
  ).each do |p|
    describe package p do
      it { should be_installed }
    end
  end

  %w(
    jenkins
    haproxy
  ).each do |s|
    describe service s do
      it { should be_enabled }
      it { should be_running }
    end
  end

  describe package "java-#{jdk_ver}-openjdk-headless" do
    it { should be_installed }
  end

  %w(80 443 8080).each do |p|
    describe port(p) do
      it { should be_listening }
    end
  end

  # TLS version, cipher, SNI and Host trail the httplog fields
  describe file('/etc/haproxy/haproxy.cfg') do
    its('content') { should include '%{+Q}r %sslv %sslc %[ssl_fc_sni] %[var(txn.host)]"' }
  end

  describe http('http://127.0.0.1/') do
    its('status') { should eq 302 }
    its('headers.Location') { should match(%r{https://127.0.0.1/}) }
  end

  describe http('https://127.0.0.1/about/', ssl_verify: false) do
    its('headers.X-Jenkins') { should match(/2.[0-9]+/) }
  end

  # Content Security Policy is enforced on every controller (csp_enforce
  # attribute); the header must reach the browser on classic UI pages.
  describe file('/var/lib/jenkins/casc_configs/default.yml') do
    its('content') { should match(/contentSecurityPolicy:/) }
    its('content') { should match(/enforce: true/) }
  end

  describe http('https://127.0.0.1/login', ssl_verify: false) do
    its('headers.Content-Security-Policy') { should_not eq nil }
  end

  describe file('/var/lib/jenkins/plugins.txt') do
    its('content') { should match(/^csp/) }
  end

  # Deprecated plugins are removed on every controller; none may leave
  # files behind (osl_jenkins_deprecated_plugins).
  %w(
    ace-editor
    bootstrap4-api
    copy-to-slave
    ghprb
    github-organization-folder
    handlebars
    icon-shim
    jquery-detached
    momentjs
    pipeline-model-declarative-agent
    popper-api
    popper2-api
    translation
    windows-slaves
    workflow-cps-global-lib
  ).each do |plugin|
    describe file("/var/lib/jenkins/plugins/#{plugin}.jpi") do
      it { should_not exist }
    end

    describe file("/var/lib/jenkins/plugins/#{plugin}") do
      it { should_not exist }
    end
  end
end
