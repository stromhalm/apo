describe 'Synthesizer', ->
	beforeEach module 'app'

	run = (code, netStorageService, converterService) ->
		apt = {getSynthesizedNet: -> {then: (success) -> success({data: {success: true, pn: code}})}}
		dialog = {close: jasmine.createSpy('close'), scrollToBottom: angular.noop}
		ts = new TransitionSystem({name: 'CG'})
		ts.setInitState(ts.addState({label: 's0'}))
		tool = new Synthesizer()
		output = []
		tool.analyze(tool.inputOptions(ts, netStorageService), output, ts, apt, converterService, netStorageService, dialog)
		{dialog, output, net: netStorageService.getNetByName('Synthesis of CG')}

	it 'stores the labelled Petri net returned for the sample coverability graph', inject (netStorageService, converterService) ->
		result = run('.name ""\n.type LPN\n\n.places\np0\n\n.transitions\nt1[label="t1"]\n\n.flows\nt1: {1*p0} -> {}\n\n.initial_marking {3*p0}', netStorageService, converterService)
		expect(result.net.type).toBe 'pn'
		expect(result.net.getNodeByText('p0').tokens).toBe 3
		expect(result.dialog.close).toHaveBeenCalled()

	it 'reports unreadable results instead of silently closing', inject (netStorageService, converterService) ->
		result = run('invalid', netStorageService, converterService)
		expect(result.net).toBe false
		expect(result.dialog.close).not.toHaveBeenCalled()
		expect(result.output[0].name).toBe 'Error'
