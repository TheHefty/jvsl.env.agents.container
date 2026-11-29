
/** The command ids, in one place so a command module never imports the entry point. */
export const SHOW_DETECTED = 'jvsl.agentContainer.showDetected'
/** Never contributed, so never in the palette: registered so the open flow can be run again by id. */
export const OPEN = 'jvsl.agentContainer.prepare'
export const CONFIGURE = 'jvsl.agentContainer.configure'
export const BUILD = 'jvsl.agentContainer.build'
export const SHOW_WORK = 'jvsl.agentContainer.showWork'
export const PICK = 'jvsl.agentContainer.open'
export const CREATE = 'jvsl.agentContainer.create'
export const BRAINSTORM_COMMAND = 'jvsl.agentContainer.brainstorm'
export const VIEW = 'jvsl.agentContainer.view'
/** The Study view (story the-study-view), and the two commands its rows and title use. */
export const STUDY_VIEW = 'jvsl.agentContainer.study'
export const OPEN_TOPIC = 'jvsl.agentContainer.openTopic'
export const REFRESH_STUDY = 'jvsl.agentContainer.refreshStudy'
/** Request Verification (task fo3.1.2): writes the verification requests for the projects the developer names. */
export const REQUEST_VERIFICATION = 'jvsl.agentContainer.requestVerification'
