###
	This is the sidenav directive and its controller.
	The sidenav is hidden by default on small devices.
###

class SidenavController extends Controller

	constructor: ($mdSidenav, $state, netStorageService, $mdDialog) ->

		@newName = ""

		# Toogle sidenav on small devices
		@toggleSideMenu = ->
			$mdSidenav("left-menu").toggle()

		# The currently aktive net is highlighted in the sidenav
		@isNet = (net) ->
			$state.is "editor", name: net.name

		# Change the currently active net in the editor
		@goToNet = (net) ->
			$state.go "editor", name: net.name
			$mdSidenav("left-menu").close()

		# Validate the name of a new net
		@nameValidation = netStorageService.validateName

		@showNameError = (form) ->
			return false if not form?.netName
			(form.$submitted or form.netName.$touched) and form.netName.$invalid

		@showTypeError = (form) ->
			return false if not form?.netType
			(form.$submitted or form.netType.$touched) and form.netType.$invalid

		# Create a new net via the sidenav's form
		@createNewNet = (name, type, form, event) ->
			form.$setSubmitted?()
			form.netName.$setTouched?() if not name
			form.netType.$setTouched?() if not type
			if (!name or !type or @nameValidation(name) isnt true)
			else
				if type is "PN" then success = netStorageService.addNet(new PetriNet({name: name}))
				else if type is "LTS" then success = netStorageService.addNet(new TransitionSystem({name: name}))
				@newName = ""
				@newType = ""
				form.$setPristine?()
				form.$setUntouched?()
				$state.go "editor", name: name if success isnt false

		@duplicateNet = (net, event) =>
			event.stopPropagation()
			@goToNet(netStorageService.duplicateNet(net))

		# Delete a net via the sidebar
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

		# load all nets, direct acess to storage for 2-way-binding
		@nets = netStorageService.nets

class Sidenav extends Directive
	constructor: ->
		return {
			templateUrl: "views/directives/sidenav.html"
			controller: SidenavController
			controllerAs: "sn"
		}
