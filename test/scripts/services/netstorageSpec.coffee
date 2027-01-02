describe 'netStorageService', ->
	beforeEach module 'app'

	beforeEach ->
		jasmine.Expectation.addMatchers
			toEqualData: ->
				compare: (actual, expected) ->
					pass = angular.equals actual, expected
					{pass}

	it "should find a created transition system", inject ['netStorageService', (netStorageService) ->
		netName = "foo"
		netStorageService.addNet(new TransitionSystem({name: netName}))
		expect(netStorageService.getNetByName(netName).name).toEqualData netName
		expect(netStorageService.getNetByName(netName).type).toEqualData "lts"
	]

	it "should find a created petri net", inject ['netStorageService', (netStorageService) ->
		netName = "foo"
		netStorageService.addNet(new PetriNet({name: netName}))
		expect(netStorageService.getNetByName(netName).name).toEqualData netName
		expect(netStorageService.getNetByName(netName).type).toEqualData "pn"
	]

	it "should delete a transition system", inject ['netStorageService', (netStorageService) ->
		netName = "foo"
		netStorageService.addNet(new TransitionSystem({name: netName}))
		netStorageService.deleteNet(netName)
		expect(netStorageService.getNetByName(netName)).toEqualData false
	]

	it "should delete a petri net", inject ['netStorageService', (netStorageService) ->
		netName = "foo"
		netStorageService.addNet(new PetriNet({name: netName}))
		netStorageService.deleteNet(netName)
		expect(netStorageService.getNetByName(netName)).toEqualData false
	]

	it "should delete a net with a percent sign in its name", ->
		module ($provide) ->
			$provide.value '$stateParams', {name: "50%"}
			$provide.value '$state', {go: jasmine.createSpy('go')}
			return

		inject (netStorageService, $state) ->
			netStorageService.addNet(new PetriNet({name: "50%"}))
			netStorageService.deleteNet("50%")
			expect(netStorageService.getNetByName("50%")).toBe false
			expect($state.go).toHaveBeenCalled()

	describe "with the changed sample net open", ->
		beforeEach module ($provide) ->
			$provide.value '$stateParams', {name: "Sample Net"}
			$provide.value '$state', {go: jasmine.createSpy('go')}
			return

		beforeEach inject (netStorageService) ->
			netStorageService.getNetByName("Sample Net").addNode(new Place({label: "new"}))

		expectFreshSampleNet = inject (netStorageService, $state) ->
			expect(node.label for node in netStorageService.getNetByName("Sample Net").nodes).toEqual ["p1", "p2", "t1"]
			expect($state.go).toHaveBeenCalledWith("editor", {name: "Sample Net"}, {reload: true})

		it "should open a fresh sample net after deleting it", ->
			inject (netStorageService) -> netStorageService.deleteNet("Sample Net")
			expectFreshSampleNet()

		it "should open a fresh sample net after resetting the storage", ->
			inject (netStorageService) -> netStorageService.resetStorage()
			expectFreshSampleNet()

	it "should validate the names of nets", inject ['netStorageService', (netStorageService) ->
		netStorageService.addNet(new PetriNet({name: "foo"}))
		expect(netStorageService.validateName("bar")).toBe true
		expect(netStorageService.validateName("foo")).toBe "A net with this name already exists"
		expect(netStorageService.validateName("foo", "foo")).toBe true
		expect(netStorageService.validateName("b\"ar")).toBe "The name can't contain \""
	]

	describe "restoring stored nets", ->
		# The browser storage only contains plain data without class methods
		toStoredData = (nets) -> JSON.parse(JSON.stringify(nets))

		useStoredNets = (nets) ->
			module ($provide) ->
				$provide.value '$localStorage', {$default: -> {nets: toStoredData(nets)}}
				return

		it "should restore all nets in their original order", ->
			names = ["first", "second", "third", "fourth"]
			useStoredNets(new PetriNet({name: name}) for name in names)

			inject (netStorageService) ->
				expect(net.name for net in netStorageService.nets).toEqual names
				expect(net instanceof PetriNet).toBe true for net in netStorageService.nets

		it "should restore the edges of a transition system", ->
			ts = new TransitionSystem({name: "foo"})
			a = ts.addNode(new State({label: "a"}))
			b = ts.addNode(new State({label: "b"}))
			ts.addEdge(new TsEdge({source: a, target: b, right: 1, labelsRight: ["x"]}))
			ts.setInitState(a)
			useStoredNets([ts])

			inject (netStorageService, converterService) ->
				# Restore twice, as the restored net is stored again
				restored = netStorageService.nets[0]
				restored = converterService.getNetFromData(toStoredData(restored))

				[edge, initEdge] = restored.edges
				expect(edge instanceof TsEdge).toBe true
				expect([edge.source.label, edge.target.label, edge.getText()]).toEqual ["a", "b", "x"]
				expect(initEdge instanceof TsInitEdge).toBe true
				expect(restored.getInitState().label).toBe "a"

	it 'duplicates a net with unique names, independent tokens, weights and positions', inject (netStorageService) ->
		original = netStorageService.getNetByName('Sample Net')
		original.nodes[0].x = 125
		original.nodes[0].fixed = true
		original.simulation = {stop: angular.noop}
		copy = netStorageService.duplicateNet(original)
		another = netStorageService.duplicateNet(original)
		expect(copy.name).toBe 'Copy of Sample Net'
		expect(another.name).toBe 'Copy of Sample Net (2)'
		expect(netStorageService.getNetByName(copy.name)).toBe copy
		expect(copy.simulation).toBeUndefined()
		expect(copy.nodes[0].x).toBe 125
		expect(copy.nodes[0].fixed).toBe true
		expect(copy.edges[0].target).toBe copy.nodes[0]
		expect(copy.fireTransition(copy.nodes[2])).toBe true
		expect(copy.nodes[0].tokens).toBe 7
		copy.edges[0].right = 10
		copy.nodes[0].x = 50
		expect(original.nodes[0].tokens).toBe 5
		expect(original.nodes[0].x).toBe 125
		expect(original.edges[0].right).toBe 2

	it 'duplicates a transition system with its initial state and independent label lists', inject (netStorageService) ->
		ts = new TransitionSystem({name: '50% & α'})
		a = ts.addState({label: 'a', labelsToSelf: ['loop']})
		b = ts.addState({label: 'b'})
		ts.addEdge(new TsEdge({source: a, target: b, right: 1, labelsRight: ['x']}))
		ts.setInitState(a)
		copy = netStorageService.duplicateNet(ts)
		expect(copy.getInitState()).toBe copy.nodes[0]
		copy.getInitState().labelsToSelf.pop()
		copy.edges[0].labelsRight.push('y')
		expect(a.labelsToSelf).toEqual ['loop']
		expect(ts.edges[0].labelsRight).toEqual ['x']
