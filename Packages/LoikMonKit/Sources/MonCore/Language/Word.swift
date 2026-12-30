import Foundation

/// The words on the screen. Their texts are in `Resources/words.json`, in English, Burmese and Mon. A test checks that
/// both lists agree.
public enum Word: String, CaseIterable, Sendable {
    case about, aboutTime, actualSize, addExplained, addPageNumbers, againAsk, againButton, againGo, againTurn
    case againWhy, allChecked, allCheckedState, allPages, already, asText, author, back, badLong, badMissing
    case badRepeats, blankPage, blockBad, blockEmpty, blockFailed, blockLoading, blockMemory, blockReading
    case blockReplaced, blockWaiting, bold, bookLanguage, bookTitle, burmese, busy, canStart, cancel, checkExplained
    case choose, clearAsk, clearBlocks, clearWhy, cleared, close, copied, copyText, cover, coverChange, coverFirst
    case coverNone, coverOwn, coverPick, coverType, credits, cutMargins, cutMarginsHint, degrees, delete, deleteAsk
    case deleteWhy, diskProblem, documentName, documents, drawBlock, drawHint, dropFiles, dropNow, earlier, english
    case epubHint, exportAll, exportButton, exportChecked, exportExplained, exportThis, exportTitle, exported
    case failedDamagedModel, failedMark, failedMemory, failedNoModel, failedOther, failedPage, fileDamaged
    case filePassword, fileProblem, fileType, find, findButton, findHint, findTitle, fitWidth, format, found
    case foundNone, freeHint, general, goOn, heading, help, hero, home, hours, italic, joinPrevious, keyJoin
    case keyPage, keySplit, keyStyle, kinds, language, largerText, later, loading, making, markDone, markHint
    case minutes, modelAutomatic, modelBack, modelBackWhy, modelDamaged, modelDiskFull, modelDownload
    case modelDownloading, modelInstalled, modelLook, modelLooking, modelNeeded, modelNeededWhy, modelNeedsApp
    case modelNewest, modelNone, modelOffline, modelPreparing, modelServer, modelTitle, modelUpdate
    case modelUpdateButton, modelUpdateWhy, mon, moreFiles, morePage, moveDown, moveUp, needsLook, newPages, next
    case nextPage, noDocuments, noText, notReadYet, `open`, optional, original, page, pageList, pageNumbers, pages
    case pagesExplained, paragraph, pause, pausedLine, pausing, pdfHint, pickHint, pictures, placing, plainText
    case previousPage, privacy, rangeBad, rangeHint, rangeNone, readMark, readingLine, redo, removeFile
    case removeFileAsk, removeFileWhy, removeParagraph, removed, rename, replaceAll, replaceWith, replaced
    case replacedNone, restore, restoreAsk, restoreGo, restoreWhy, reveal, save, saved, saving, selectDocument
    case settings, setupTitle, shortcuts, showBlocks, smallerText, somePages, start, stateCheck, stateFailed
    case stateNew, statePaused, stateReading, stateWaiting, stepAdd, stepCheck, stepExport, stepPages, textHint
    case textOnly, textPanel, textSize, timeLeft, toEditor, toRead, tryAgain, turn, typeHere, underOneMinute, undo
    case undoIt, unknown, unmark, unsaved, version, waitingAgain, waitingDraw, waitingLine, waitingPage, warnCheck
    case warnWaiting, welcomeExplained, whichPages, wordHint, year, yearHint, yearWrong, zoomIn, zoomOut
}
