###
	The coverability analyzer can generate the petri nets coverability graph via angular-apt.
###

class @CoverabilityAnalyzer extends @Analyzer
	constructor: () ->
		super()
		@icon = "call_merge"
		@name = "Coverability Graph"
		@description =  "Compute a petri net's coverability graph"

	# Ask for the new nets name
	inputOptions: (currentNet, netStorageService) ->
		[
			{
				name: "Name of the new transition system"
				type: "text"
				value: "CG of #{currentNet.name}"
				validation: netStorageService.validateName
			}
		]

	# connect to angular-apt
	analyze: (inputOptions, outputElements, currentNet, apt, converterService, netStorageService, formDialogService) ->
		aptNet = converterService.getServerAptFromNet(currentNet)
		@handleResponse apt.getCoverabilityGraph(aptNet), outputElements, formDialogService, (data) ->
			covGraph = converterService.getNetFromServerApt(data.lts)
			covGraph.name = inputOptions[0].value
			netStorageService.addNet(covGraph)
			formDialogService.close()
		return false # do not close immediately
