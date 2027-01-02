###
	This is the menubar directive and its controller.
	It is used to show net sensitive menus and submenus above the editor.
###

class MenubarController extends Controller
	constructor: ($mdDialog, netStorageService, $state, aptService, svgExportService, formDialogService, converterService, renameDialogService, $timeout, $rootScope) ->

		@releaseMenuFocus = (event) ->
			button = event?.currentTarget ? event?.target?.closest?('button')
			button?.blur?()
			document.activeElement?.blur?()
			return

		# Show
		@createNet = (event, type) ->
			formDialogService.runDialog
				title: "Create #{type}"
				text: "Enter a name for the new #{type}."
				event: event
				formElements: [{
					type: "text"
					name: "Name"
					validation: netStorageService.validateName
				}]
			.then (formElements) ->
				if formElements
					switch type
						when "petri net" then newNet = new PetriNet({name: formElements[0].value})
						else newNet = new TransitionSystem({name: formElements[0].value})
					success = netStorageService.addNet(newNet)
					$state.go "editor", name: newNet.name if success isnt false

		@duplicateNet = (net) ->
			copy = netStorageService.duplicateNet(net)
			$state.go "editor", name: copy.name

		@renameNet = (oldName, event) -> renameDialogService.open(oldName, event)

		@deleteNet = (net, event) ->
			$mdDialog.show $mdDialog.confirm
				title: "Delete Net"
				textContent: "Do you really want to delete the net '#{net.name}'?"
				ok: "Delete"
				cancel: "Cancel"
				targetEvent: event # To animate the dialog to/from the click
			.then(
				-> netStorageService.deleteNet(net.name)
				->
			)

		@showAPT = (net, event) ->
			if error = net.aptError?()
				return formDialogService.runDialog
					title: "APT Export"
					event: event
					staticError: -> error
			output =
				type: "code"
				name: "Generated Code"
				value: converterService.getAptFromNet(net)
			positions =
				type: "checkbox"
				name: "Include node positions"
				value: false
				onchange: -> output.value = converterService.getAptFromNet(net, {withPositions: positions.value})
			formDialogService.runDialog({
				title: "APT Export"
				ok: "download"
				cancel: false
				event: event
				formElements: [positions]
				outputElements: [output]
				onComplete: () ->
					element = document.createElement('a')
					element.setAttribute('href', 'data:text/plain;charset=utf-8,' + encodeURIComponent(output.value))
					element.setAttribute('target', '_blank')
					element.setAttribute('download', net.name + ".apt")
					element.style.display = 'none'
					document.body.appendChild(element)
					element.click()
					document.body.removeChild(element)
					return false # do not close dialog after download
			})

		@exportSVG = (net) ->
			svgExportService.download(net.name, document.querySelector('.editor-canvas .canvas-surface'))

		@importAPT = (event) ->
			formDialogService.runDialog({
				title: "APT Import"
				text: "Insert APT code here to import a net"
				ok: "import"
				event: event
				formElements: [
					{
						type: "file"
						name: "Upload .apt-File"
						onfileload: (text) ->
							angular.element(document.getElementById('form-bottom')).scope().dialog.setInput(1, text)
					}
					{
						type: "code"
						name: "Insert Code"
						validation: (value) ->
							return "" if not value
							return "No valid APT net" if not value.split(".name \"")[1]
							return "A net with this name already exists" if netStorageService.getNetByName(value.split(".name \"")[1].split("\"")[0])
							return true
					}
					{
						type: "checkbox"
						name: "Normalize APT Code before import"
						value: true
						showIf: () -> $rootScope.online
					}
				]
			})
			.then (formElements) ->
				if formElements

					showError = (message) ->
						$mdDialog.show $mdDialog.alert
							title: "APT Import"
							textContent: message
							ok: "OK"

					importCode = (code, originalCode) ->
						net = converterService.getNetFromApt(code, originalCode)
						return showError("Check the APT syntax and node references.") unless net
						return showError("Check the net name.") unless netStorageService.addNet(net)
						$state.go "editor", name: net.name

					if formElements[2].value and $rootScope.online
						aptService.normalizeApt(formElements[1].value).then(
							(response) -> if response.data.error then showError(response.data.error) else importCode(response.data.apt, formElements[1].value)
							-> showError("Couldn't connect to the APT server.")
						)
					else
						importCode(formElements[1].value)

		@startAnalyzer = (analyzer, net, event) ->
			analyzer.run(aptService, netStorageService, converterService, net, formDialogService, event, $rootScope.online)

class Menubar extends Directive
	constructor: ->
		return {
			templateUrl: "views/directives/menubar.html"
			controller: MenubarController
			controllerAs: "mb"
		}
