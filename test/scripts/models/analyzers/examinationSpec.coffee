describe 'Petri net and transition system examinations', ->
	beforeEach module 'app'

	it 'uses the matching endpoint and replaces old results with decoded values', inject (converterService) ->
		response = {then: (success) -> success({data: {safe: true, plain: false, node: 'p_x2e_1', count: 2}})}
		apt =
			examinePn: jasmine.createSpy('pn').and.returnValue(response)
			examineLts: jasmine.createSpy('lts').and.returnValue(response)
		for net in [new PetriNet({name: 'PN'}), new TransitionSystem({name: 'LTS'})]
			output = [{name: 'old'}]
			net.analyzers[0].analyze([], output, net, apt, converterService)
			expect(item.value for item in output).toEqual ['Yes', 'No', 'p.1', 2]
		expect(apt.examinePn.calls.mostRecent().args[0]).toContain '.type PN'
		expect(apt.examineLts.calls.mostRecent().args[0]).toContain '.type LTS'
