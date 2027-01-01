describe 'renameDialogService', ->
	beforeEach module 'app'

	it 'renames the net and opens it under its new name', ->
		dialog = null
		module ($provide, $urlRouterProvider) ->
			$urlRouterProvider.deferIntercept()
			$provide.value '$state', {go: jasmine.createSpy('go')}
			$provide.value 'formDialogService', runDialog: (options) ->
				dialog = options
				{then: (callback) -> callback([{value: "new"}])}
			return

		inject (renameDialogService, netStorageService, $state) ->
			netStorageService.addNet(new PetriNet({name: "old"}))
			netStorageService.addNet(new PetriNet({name: "other"}))
			renameDialogService.open("old")

			expect(netStorageService.getNetByName("old")).toBe false
			expect(netStorageService.getNetByName("new").type).toBe "pn"
			expect($state.go).toHaveBeenCalledWith("editor", {name: "new"})

			validate = dialog.formElements[0].validation
			expect(validate("old")).toBe true
			expect(validate("other")).toBe "A net with this name already exists"
