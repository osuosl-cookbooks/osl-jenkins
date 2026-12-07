control 'ibmz-ci' do
  describe command 'journalctl -u jenkins' do
    its('stdout') { should_not match(/SEVERE: Failed Loading plugin/) }
  end

  describe command '/usr/local/bin/jenkins-plugin-cli -l' do
    %w(
      ansicolor
      basic-branch-build-strategies
      build-monitor-plugin
      build-timeout
      cloud-stats
      config-file-provider
      disable-github-multibranch-status
      docker-java-api
      docker-plugin
      email-ext
      emailext-template
      embeddable-build-status
      extended-read-permission
      job-restrictions
      jquery
      label-linked-jobs
      nodelabelparameter
      pipeline-githubnotify-step
      pipeline-multibranch-defaults
      resource-disposer
    ).each do |plugin|
      its('stdout') { should match(/^#{plugin} /) }
    end
  end
end
