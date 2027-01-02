describe 'sidenav', ->
	beforeEach module 'app'
	beforeEach module ($provide, $urlRouterProvider) ->
		$urlRouterProvider.deferIntercept()
		$provide.value '$state', {go: jasmine.createSpy('go'), is: -> false}
		$provide.value '$mdSidenav', -> {close: angular.noop}
		return

	it 'opens only the copy when clicking Duplicate net in the sidebar', inject ($compile, $rootScope, $state, netStorageService) ->
		scope = $rootScope.$new()
		sidebar = $compile('<sidenav></sidenav>')(scope)
		$rootScope.$digest()
		sidebar[0].querySelector('[aria-label="Duplicate net"]').dispatchEvent(new MouseEvent('click', {bubbles: true}))
		expect(netStorageService.nets.length).toBe 2
		expect($state.go.calls.count()).toBe 1
		expect($state.go).toHaveBeenCalledWith('editor', {name: 'Copy of Sample Net'})
		scope.$destroy()
		sidebar.remove()
