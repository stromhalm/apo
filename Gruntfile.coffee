# Use the same pinned libraries, in dependency order, for the app and Karma.
vendorJs = [
	'angular/angular.min.js'
	'angular-animate/angular-animate.min.js'
	'angular-aria/angular-aria.min.js'
	'angular-messages/angular-messages.min.js'
	'@uirouter/angularjs/release/angular-ui-router.min.js'
	'angular-material/angular-material.min.js'
	'angular-material-icons/angular-material-icons.min.js'
	'ngstorage/ngStorage.min.js'
	'd3/d3.min.js'
]
vendorCss = ['angular-material/angular-material.min.css']
vendorMaps = (file + '.map' for file in vendorJs)
licenses = (require('path').posix.dirname(file) + '/LICENSE*' for file in vendorJs)
licenses.push '@uirouter/angularjs/LICENSE', '@uirouter/core/LICENSE'

testFiles = (scripts) ->
	("dist/vendor/#{file}" for file in vendorJs).concat(
		'dist/styles/*.css', 'node_modules/angular-mocks/angular-mocks.js', scripts, 'test/**/*.{coffee,js}'
	)

# Build configurations
module.exports = (grunt) ->
	require('load-grunt-tasks')(grunt)
	require('time-grunt')(grunt)

	grunt.initConfig
		settings:
			distDirectory: 'dist'
			srcDirectory: 'src'
			tempDirectory: '.temp'

		# Deletes dist and .temp directories
		# The .temp directory is used during the build process
		# The dist directory contains the artifacts of the build
		# These directories should be deleted before subsequent builds
		# These directories are not committed to source control
		clean:
			working: [
				'<%= settings.tempDirectory %>'
				'<%= settings.distDirectory %>'
			]
			js: [
				'<%= settings.tempDirectory %>/scripts/**/*.js'
				'<%= settings.tempDirectory %>/scripts/**/*.map'
				'<%= settings.tempDirectory %>/scripts/**/*.coffee'
				'!<%= settings.tempDirectory %>/scripts/**/*.min.js'
				'!<%= settings.tempDirectory %>/scripts/scripts.js.map'
			]

		# Compiles CoffeeScript (.coffee) files to JavaScript (.js)
		coffee:
			app:
				files: [
					cwd: '<%= settings.tempDirectory %>'
					src: '**/*.coffee'
					dest: '<%= settings.tempDirectory %>'
					expand: true
					ext: '.js'
				]
				options:
					sourceMap: false

		# Lints CoffeeScript files
		coffeelint:
			app:
				files: [
					cwd: ''
					src: [
						'src/**/*.coffee'
						'!src/scripts/libs/**'
					]
				]
				options:
					indentation:
						value: 1
					max_line_length:
						level: 'ignore'
					no_tabs:
						level: 'ignore'

		# Sets up a web server
		connect:
			app:
				options:
					base: '<%= settings.distDirectory %>'
					hostname: '0.0.0.0' # make server accessible via the network
					livereload: true
					middleware: (connect, options, middlewares) ->

						# enable Angular's HTML5 mode
						modRewrite = require 'connect-modrewrite'
						middlewares.unshift(modRewrite(['!\\.html|\\.js|\\.svg|\\.css|\\.png$ /index.html [L]']));
						return middlewares;

					open: true

		# Copies directories and files from one location to another
		copy:
			app:
				files: [
					cwd: '<%= settings.srcDirectory %>'
					src: '**'
					dest: '<%= settings.tempDirectory %>'
					expand: true
				,
					cwd: 'node_modules'
					src: vendorJs.concat(vendorCss, vendorMaps, licenses)
					filter: 'isFile'
					dest: '<%= settings.tempDirectory %>/vendor'
					expand: true
				]
			dev:
				cwd: '<%= settings.tempDirectory %>'
				src: '**'
				dest: '<%= settings.distDirectory %>'
				expand: true
			prod:
				files: [
					cwd: '<%= settings.tempDirectory %>'
					src: [
						'vendor/**'
						'**/*.{gif,jpeg,jpg,png,webp,svg,ico}'
						'**/*.{css,js,html,map,config,appcache}'
						]
					dest: '<%= settings.distDirectory %>'
					expand: true
				]

		# Runs unit tests using karma
		karma:
			options:
				browsers: ['Firefox']
				frameworks: ['jasmine']
				preprocessors:
					'**/*.coffee': 'coffee'
				reporters: ['spec']
				singleRun: true
			unit:
				options:
					files: testFiles(['dist/scripts/main.js', 'dist/scripts/**/*.js'])
			prod:
				options:
					files: testFiles(['dist/scripts/scripts.min.*.js'])

		# Compile LESS (.less) files to CSS (.css)
		less:
			app:
				files:
					'.temp/styles/styles.css': '.temp/styles/**.less'

		# Convert CoffeeScript classes to AngularJS modules
		ngClassify:
			app:
				files: [
					cwd: '<%= settings.tempDirectory %>'
					src: '**/*.coffee'
					dest: '<%= settings.tempDirectory %>'
					expand: true
				]

		cacheBust:
			taskName:
				options:
					assets: [
						'.temp/scripts/**/*.js'
						'.temp/styles/styles.css'
					]
					deleteOriginals: true
				src: []

		includeSource:
			options:
				basePath: '.temp'
			myTarget:
				files:
					'.temp/index.html': '.temp/index.html'

		template:
			dev:
				files: '.temp/index.html': '.temp/index.html'
				vendorJs: vendorJs
				vendorCss: vendorCss
			prod:
				files: '.temp/index.html': '.temp/index.html'
				environment: 'prod'
				vendorJs: vendorJs
				vendorCss: vendorCss

		ngtemplates:
			app:
				cwd: '.temp',
				src: 'views/**/*.html',
				dest: '.temp/scripts/templates.js'
				options:
					htmlmin:
						# Would remove the value of our own draggable="node" attribute
						collapseBooleanAttributes:      false
						collapseWhitespace:             true
						removeAttributeQuotes:          true
						removeComments:                 true
						removeEmptyAttributes:          true
						removeRedundantAttributes:      true
						removeScriptTypeAttributes:     true
						removeStyleLinkTypeAttributes:  true

		uglify:
			options:
				mangle: false
			my_target:
				files:
					'.temp/scripts/scripts.min.js': '.temp/scripts/scripts.js'

		concat:
			options:
				separator: ';'
				sourceMap: true
			dist:
				src: ['.temp/scripts/*.js', '.temp/scripts/**/*.js']
				dest: '.temp/scripts/scripts.js'

		# Run tasks when monitored files change
		watch:
			basic:
				files: [
					'src/fonts/**'
					'src/images/**'
					'src/scripts/**/*.js'
					'src/styles/**/*.css'
					'src/**/*.html'
				]
				tasks: [
					'copy:app'
					'less'
					'includeSource'
					'template:dev'
					'copy:dev'
				]
				options:
					livereload: true
					nospawn: true
			coffee:
				files: 'src/scripts/**/*.coffee'
				tasks: [
					'clean:working'
					'coffeelint'
					'copy:app'
					'ngClassify:app'
					'coffee:app'
					'less'
					'includeSource'
					'template:dev'
					'copy:dev'
					#'karma:unit'
				]
				options:
					livereload: true
					nospawn: true
			less:
				files: 'src/styles/**/*.less'
				tasks: [
					'copy:app'
					'less'
					'template:dev'
					'includeSource'
					'copy:dev'
				]
				options:
					livereload: true
					nospawn: true
			test:
				files: 'test/**/*.*'
				tasks: [
					'karma:unit'
				]
			# Used to keep the web server alive
			none:
				files: 'none'
				options:
					livereload: true


	# Compiles the app with non-optimized build settings
	# Places the build artifacts in the dist directory
	# Enter the following command at the command line to execute this build task:
	# grunt build
	grunt.registerTask 'build', [
		'clean:working'
		'coffeelint'
		'copy:app'
		'ngClassify'
		'coffee:app'
		'less'
		'includeSource'
		'template:dev'
		'copy:dev'
	]

	# Compiles the app with non-optimized build settings
	# Places the build artifacts in the dist directory
	# Opens the app in the default browser
	# Watches for file changes, and compiles and reloads the web browser upon change
	# Enter the following command at the command line to execute this build task:
	# grunt or grunt default
	grunt.registerTask 'default', [
		'build'
		'connect'
		'watch'
	]

	# Identical to the default build task
	# Compiles the app with non-optimized build settings
	# Places the build artifacts in the dist directory
	# Opens the app in the default browser
	# Watches for file changes, and compiles and reloads the web browser upon change
	# Enter the following command at the command line to execute this build task:
	# grunt dev
	grunt.registerTask 'dev', [
		'default'
	]

	# Compiles the app with optimized build settings
	# Places the build artifacts in the dist directory
	# Enter the following command at the command line to execute this build task:
	# grunt prod
	grunt.registerTask 'prod', [
		'clean:working'
		'coffeelint'
		'copy:app'
		'ngClassify'
		'coffee:app'
		'less'
		'ngtemplates'
		'concat'
		'uglify'
		'clean:js'
		'cacheBust'
		'template:prod'
		'includeSource'
		'copy:prod'
	]

	# Opens the app in the default browser
	# Build artifacts must be in the dist directory via a prior grunt build, grunt, grunt dev, or grunt prod
	# Enter the following command at the command line to execute this build task:
	# grunt server
	grunt.registerTask 'server', [
		'connect'
		'watch:none'
	]

	# Looks like the prevailing winds are pointing to use 'serve' instead of 'server'
	# Why not both?  :)
	# grunt serve
	grunt.registerTask 'serve', [
		'server'
	]

	# Compiles the app with non-optimized build settings
	# Places the build artifacts in the dist directory
	# Runs unit tests via karma, using the same minified templates as the optimized build
	# Enter the following command at the command line to execute this build task:
	# grunt test
	grunt.registerTask 'test', [
		'build'
		'ngtemplates'
		'copy:dev'
		'karma:unit'
	]
