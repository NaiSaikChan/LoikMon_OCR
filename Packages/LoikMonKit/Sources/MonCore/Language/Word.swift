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
    case filePassword, fileProblem, fileType, find, findButton, findHint, findTitle, fitWidth, font, fontNoMon
    case fontNotInside, fontsOfApp, fontsOfMac, fontsOther, format, found, foundNone, freeHint, general, goOn
    case heading, help, hero, home, hours, italic, joinPrevious, keyJoin, keyPage, keySplit, keyStyle, kinds
    case language, largerText, later, loading, making, markDone, markHint, minutes, modelAutomatic, modelBack
    case modelBackWhy, modelDamaged, modelDiskFull, modelDownload, modelDownloading, modelInstalled, modelLook
    case modelLooking, modelNeeded, modelNeededWhy, modelNeedsApp, modelNewest, modelNone, modelOffline
    case modelPreparing, modelServer, modelTitle, modelUpdate, modelUpdateButton, modelUpdateWhy, mon, moreFiles
    case morePage, moveDown, moveUp, needsLook, newPages, next, nextPage, noDocuments, noText, notReadYet, `open`
    case optional, original, page, pageList, pageNumbers, pages, pagesExplained, paragraph, pause, pausedLine
    case pausing, pdfHint, pickHint, pictures, placing, plainText, previousPage, privacy, rangeBad, rangeHint
    case rangeNone, readMark, readingLine, redo, removeFile, removeFileAsk, removeFileWhy, removeParagraph, removed
    case rename, replaceAll, replaceWith, replaced, replacedNone, restore, restoreAsk, restoreGo, restoreWhy, reveal
    case save, saved, saving, selectDocument, settings, setupTitle, shortcuts, showBlocks, smallerText, somePages
    case start, stateCheck, stateFailed, stateNew, statePaused, stateReading, stateWaiting, stepAdd, stepCheck
    case stepExport, stepPages, textHint, textOnly, textPanel, textSize, timeLeft, toEditor, toRead, tryAgain, turn
    case typeHere, underOneMinute, undo, undoIt, unknown, unmark, unsaved, version, waitingAgain, waitingDraw
    case waitingLine, waitingPage, warnCheck, warnWaiting, welcomeExplained, whichPages, wordHint, year, yearHint
    case yearWrong, zoomIn, zoomOut
}
