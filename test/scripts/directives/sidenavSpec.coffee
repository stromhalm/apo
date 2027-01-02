describe 'sidenav', ->
	beforeEach module 'app'
	beforeEach module ($provide, $urlRouterProvider) ->
		$urlRouterProvider.deferIntercept()
		$provide.value '$state', {go: jasmine.createSpy('go'), is: -> false}
		$provide.value '$mdSidenav', -> {close: angular.noop}
		return

	it 'keeps Delete and leaves duplication to the File menu', inject ($compile, $rootScope) ->
		scope = $rootScope.$new()
		sidebar = $compile('<sidenav></sidenav>')(scope)
		$rootScope.$digest()
		expect(sidebar[0].querySelector('[aria-label="Delete net"]')).not.toBeNull()
		expect(sidebar[0].querySelector('[ng-click*="duplicateNet"]')).toBeNull()
		scope.$destroy()
		sidebar.remove()
