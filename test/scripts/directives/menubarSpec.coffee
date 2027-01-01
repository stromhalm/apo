describe 'menubar controller', ->
	aptService = null
	formElements = null

	beforeEach module 'app'

	beforeEach module ($provide, $urlRouterProvider) ->
		$urlRouterProvider.deferIntercept()
		aptService = {normalizeApt: jasmine.createSpy('normalizeApt')}
		$provide.value 'aptService', aptService
		$provide.value 'formDialogService', {runDialog: -> {then: (callback) -> callback(formElements)}}
		$provide.value '$state', {go: jasmine.createSpy('go')}
		return

	it 'normalizes APT code before importing it', inject ($controller, $rootScope, netStorageService) ->
		normalizedCode = '.name "imported"\n.type LTS\n.states\na[initial]\n.labels\n.arcs\n'
		aptService.normalizeApt.and.returnValue({then: (callback) -> callback({data: {apt: normalizedCode}})})
		formElements = [{}, {value: "original code"}, {value: true}]
		$rootScope.online = true

		$controller('menubarControllerController').importAPT()

		expect(aptService.normalizeApt).toHaveBeenCalledWith("original code")
		expect(netStorageService.getNetByName("imported").type).toBe "lts"
