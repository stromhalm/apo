###
	The coverability analyzer can generate the petri nets coverability graph via angular-apt.
###

class @ExaminePn extends @Analyzer
	constructor: () ->
		super()
		@icon = "playlist_add_check"
		@name = "Petri Net Analysis"
		@description =  "Perform various tests on a petri net at once."
		@ok = "Start Tests"

	# connect to angular-apt
	analyze: (inputOptions, outputElements, currentNet, apt, converterService, netStorageService, formDialogService) ->
		aptNet = converterService.getServerAptFromNet(currentNet)
		@handleResponse apt.examinePn(aptNet), outputElements, formDialogService, (data) ->
			outputElements.splice(0) while outputElements.length > 0 # clear outputElements
			for test, result of data
				result = "Yes" if result is true
				result = "No" if result is false
				result = converterService.decodeName(result) if typeof result is "string"
				outputElements.push(
					{
						name: test
						value: result
						type: "text"
						flex: 20
					}
				)
		return false # do not close imediatly
