require_relative '../../spec_helper'

describe 'osl-jenkins::powerci' do
  ALL_PLATFORMS.each do |p|
    context "#{p[:platform]} #{p[:version]}" do
      cached(:chef_run) do
        ChefSpec::SoloRunner.new(p).converge(described_recipe)
      end
      include_context 'common_stubs'
      before do
        stub_data_bag_item('osl_jenkins', 'powerci').and_return(
          admin_users: ['testadmin'],
          normal_users: ['testuser'],
          'oauth' => {
            'powerci' => {
              client_id: '123456789',
              client_secret: '0987654321',
            },
          },
          'git' => {
            'powerci' => {
              'user' => 'powerci',
              'token' => 'powerci',
            },
          },
          'ssh' => {
            'powerci-docker' => {
              'private_key' => 'powerci_private_key',
            },
          }
        )
        stub_search('node', 'roles:powerci_docker').and_return(
          [
            {
              ipaddress: '192.168.0.1',
              fqdn: 'powerci-docker1.example.org',
            },
            {
              ipaddress: '192.168.0.2',
              fqdn: 'powerci-docker2.example.org',
            },
          ]
        )
      end
      it 'converges successfully' do
        expect { chef_run }.to_not raise_error
      end
      it do
        is_expected.to create_osl_jenkins_install('powerci.osuosl.org').with(
          admin_address: 'nobody@osuosl.org',
          num_executors: 0,
          plugins: %w(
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
            github-oauth
            job-restrictions
            jquery
            label-linked-jobs
            nodelabelparameter
            pipeline-githubnotify-step
            pipeline-multibranch-defaults
            resource-disposer
          )
        )
      end
      it { is_expected.to enable_osl_jenkins_service 'powerci' }
      it { is_expected.to start_osl_jenkins_service 'powerci' }
      it do
        is_expected.to create_osl_jenkins_config('powerci').with(
          sensitive: true,
          variables: {
            admin_users: %w(testadmin),
            client_id: '123456789',
            client_secret: '0987654321',
            docker_hosts: [
              {
                'fqdn' => 'powerci-docker1.example.org',
                'ipaddress' => '192.168.0.1',
              },
              {
                'fqdn' => 'powerci-docker2.example.org',
                'ipaddress' => '192.168.0.2',
              },
            ],
            docker_images: %w(
              osuosl/ubuntu-ppc64le:20.04
              osuosl/ubuntu-ppc64le:22.04
              osuosl/ubuntu-ppc64le:24.04
              osuosl/debian-ppc64le:11
              osuosl/debian-ppc64le:12
              osuosl/debian-ppc64le:buster
              osuosl/debian-ppc64le:unstable
              osuosl/debian-ppc64le:sid
            ),
            docker_public_key: '',
            normal_users: %w(testuser),
          }
        )
      end
      it do
        expect(chef_run.osl_jenkins_config('powerci')).to \
          notify('osl_jenkins_service[powerci]').to(:restart).delayed
      end
      context 'with docker hosts' do
        cached(:chef_run) do
          ChefSpec::SoloRunner.new(p.dup.merge(step_into: %w(osl_jenkins_config))).converge(described_recipe)
        end
        it do
          expect(chef_run).to render_file('/var/lib/jenkins/casc_configs/powerci.yml').with_content(/^  clouds:$/)
        end
        it 'gives normal users only Overall/Read globally' do
          template = chef_run.template('/var/lib/jenkins/casc_configs/powerci.yml')
          entries = YAML.safe_load(ChefSpec::Renderer.new(chef_run, template).content)['jenkins']['authorizationStrategy']['projectMatrix']['entries']
          perms = entries.to_h { |e| [e['userOrGroup']['name'], e['userOrGroup']['permissions']] }
          expect(perms['testuser']).to eq(%w(Overall/Read))
          expect(perms['testadmin']).to include('Job/Configure', 'Credentials/Create', 'Job/Delete', 'Overall/Administer')
          expect(perms['anonymous']).to eq(%w(Overall/Read))
          expect(perms['authenticated']).to eq(%w(Overall/Read))
        end
        it 'defines one cloud per docker host' do
          template = chef_run.template('/var/lib/jenkins/casc_configs/powerci.yml')
          clouds = YAML.safe_load(ChefSpec::Renderer.new(chef_run, template).content)['jenkins']['clouds']
          expect(clouds.map { |c| c['docker']['name'] }).to eq(
            %w(powerci-docker1.example.org powerci-docker2.example.org)
          )
          expect(clouds.map { |c| c['docker']['dockerApi']['dockerHost']['uri'] }).to eq(
            %w(tcp://192.168.0.1:2375 tcp://192.168.0.2:2375)
          )
        end
      end
      context 'no docker hosts' do
        cached(:chef_run) do
          ChefSpec::SoloRunner.new(p.dup.merge(step_into: %w(osl_jenkins_config))).converge(described_recipe)
        end
        before do
          stub_search('node', 'roles:powerci_docker').and_return([])
        end
        it do
          expect(chef_run).to render_file('/var/lib/jenkins/casc_configs/powerci.yml').with_content(/^unclassified:$/)
        end
        it do
          expect(chef_run).to_not render_file('/var/lib/jenkins/casc_configs/powerci.yml').with_content(/clouds:/)
        end
      end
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
        it { is_expected.to remove_osl_jenkins_plugin plugin }
      end
      it do
        expect(chef_run.osl_jenkins_plugin('ghprb')).to \
          notify('osl_jenkins_service[powerci]').to(:restart).delayed
      end
    end
  end
end
